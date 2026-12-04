# One write to memory, from any surface: recorded before any check, then applied or rejected.
class Memory::Change < ApplicationRecord
  include Listable, Validatable, Verifiable

  ORIGINS = { mcp: "mcp", maintenance: "maintenance" }.freeze
  KINDS = {
    create: "create",
    append: "append",
    edit: "edit",
    merge: "merge",
    archive: "archive",
    forget: "forget"
  }.freeze
  STATUSES = { pending: "pending", applied: "applied", rejected: "rejected" }.freeze
  # The rule recorded when the writer model itself decides a submission isn't worth keeping.
  DECLINED = "declined"
  # What the writer model may decide for a submission.
  DECISIONS = [ *KINDS.values_at(:create, :append, :edit), "reject" ].freeze
  # Starting value, to tune on real data: a less certain decision is rejected.
  MINIMUM_CONFIDENCE = 0.5
  # Both go whole into the writer's prompt and the change record.
  TARGET_SLUG_LIMIT = 200
  SOURCE_URL_LIMIT = 2048
  # MCP callers wait at most this long; the rest finishes in Memories::ChangeJob.
  INLINE_BUDGET = 20.seconds
  JOB_BUDGET = 2.minutes
  # Provider failures worth retrying later rather than rejecting the change.
  PROVIDER_ERRORS = [
    RubyLLM::RateLimitError,
    RubyLLM::ServerError,
    RubyLLM::ServiceUnavailableError,
    RubyLLM::OverloadedError,
    RubyLLM::ConnectionError
  ].freeze
  BudgetExceeded = Class.new(StandardError)
  StalePage = Class.new(StandardError)

  enum :origin, ORIGINS, validate: true
  enum :kind, KINDS, prefix: true, validate: { allow_nil: true }
  enum :status, STATUSES, default: :pending, validate: true

  belongs_to :account, counter_cache: :memory_changes_count
  belongs_to :memory, optional: true
  belongs_to :submitted_by, class_name: "Membership", optional: true

  has_one :version, class_name: "Memory::Version", inverse_of: :change

  validates :markdown, presence: true
  validates :kind, presence: true, if: :pre_decided?
  validates :rejection_rule, presence: true, if: :rejected?
  validates :source_url, format: { with: WEB_LINK }, length: { maximum: SOURCE_URL_LIMIT },
    allow_nil: true
  validates :target_slug, length: { maximum: TARGET_SLUG_LIMIT }

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  after_commit -> { Account::MemoryDay.tally(self) }, if: :settled?

  # Records a change and applies it straight away, within the inline budget.
  def self.submit(**attributes)
    create!(**attributes).tap(&:apply_inline)
  end

  def apply_inline
    apply(budget: INLINE_BUDGET)
  rescue *PROVIDER_ERRORS, BudgetExceeded, StalePage => error
    Rails.logger.info("Change #{id} finishes later: #{error.class}: #{error.message}")
    apply_later
  end

  def apply_later
    Memories::ChangeJob.perform_later(self)
  end

  # Validate, decide and write. Transient provider errors propagate so the caller can retry later.
  def apply(budget: JOB_BUDGET)
    return unless pending?

    if (violation = rule_violation)
      forget_secrets if violation.rule == "secret"
      reject(violation.rule, violation.message)
    else
      write(decide(budget))
    end
  rescue InvalidOutput => error
    reject(:invalid_output, error.message)
  rescue *PROVIDER_ERRORS
    raise
  rescue RubyLLM::Error => error
    reject(:provider_error, error.class.name)
  end

  def reject(rule, message)
    update!(status: :rejected, rejection_rule: rule, decision_reason: "#{rule}: #{message}")
  end

  # Nightly maintenance arrives with its kind, target and page already decided.
  def pre_decided?
    maintenance?
  end

  private
  # A rejected secret isn't kept, wherever in the submission it was.
  def forget_secrets
    self.markdown = self.class.without_secrets(markdown)
    self.target_slug = self.class.without_secrets(target_slug) if target_slug
    self.source_url = nil if source_url && self.class.secret_violation(source_url)
  end

  # Applied or rejected by this save; a change settles once.
  def settled?
    saved_change_to_status? && !pending?
  end

  # A page decided before it arrives is saved as submitted, so it must meet every rule; a
  # submission only needs what the writer can't fix.
  def rule_violation
    if pre_decided?
      self.class.violation_in(markdown)
    else
      self.class.submission_violation_in(markdown) ||
        self.class.secret_violation([ target_slug, source_url ].compact.join("\n"))
    end
  end

  def decide(budget)
    return submitted_decision if pre_decided?

    deadline = monotonic_now + budget
    candidates
    # Whole seconds, so writer calls share pooled provider connections (pooled per timeout).
    remaining = (deadline - monotonic_now).floor
    raise BudgetExceeded, "Subject lookup used the whole budget" unless remaining.positive?

    verify(request_timeout: remaining)
  end

  # Maintenance decided before submitting: the page submitted is the page saved.
  def submitted_decision
    Decision.new(kind:, target_slug:, markdown:, confidence:, model:, replacements: [],
      additions: [], reason: decision_reason
    )
  end

  def write(decision)
    if decision.kind == "reject"
      return update!(status: :rejected, rejection_rule: DECLINED, decision_reason: decision.reason)
    end

    if decision.confidence && decision.confidence < MINIMUM_CONFIDENCE
      return reject(:low_confidence, decision.reason)
    end
    page = page_for(decision)
    markdown = written_markdown(page, decision)
    # An append or edit that changes nothing is a decline, so the assistant isn't told it saved.
    if !pre_decided? && page.persisted? && markdown == page.body
      return update!(status: :rejected, rejection_rule: DECLINED, decision_reason: decision.reason)
    end
    if (violation = self.class.violation_in(markdown))
      raise InvalidOutput, violation.to_s
    end

    seen_digest = page.content_digest
    transaction do
      lock!
      next unless pending?

      if page.persisted?
        page.lock!
        raise StalePage, "#{page.slug} changed meanwhile" if page.content_digest != seen_digest
      end
      page.update!(body: markdown, applying_change: self)
      archive_superseded_notes(page)
      update!(status: :applied, memory: page, kind: decision.kind, decision_reason: decision.reason,
        confidence: decision.confidence, model: decision.model
      )
    end
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.is_a?(Memory)

    reject(:invalid_page, error.record.errors.full_messages.to_sentence)
  end

  def page_for(decision)
    return account.memories.build(creator: submitted_by) if decision.kind == "create"
    return account.memories.find_by!(slug: decision.target_slug) if pre_decided?

    page = candidates.find { |memory| memory.slug == decision.target_slug }
    raise InvalidOutput, "#{decision.target_slug.inspect} isn't a candidate page" unless page

    page
  end

  # A writer's append or edit names only its changes, so every line it wasn't shown (such as
  # earlier timeline lines) stays as it was. People and maintenance submit the whole page.
  def written_markdown(page, decision)
    return decision.markdown if pre_decided? || page.new_record?

    patched = Memory.patched(page.body, replacements: decision.replacements,
      additions: decision.additions
    )
    if (page.timeline_lines - Memory.list_items_under(patched, Memory::TIMELINE_HEADING)).any?
      raise InvalidOutput, "Timeline lines are never changed or removed"
    end

    patched
  rescue Memory::Markdown::PatchMismatch => error
    raise InvalidOutput, error.message
  end

  # A decision note that supersedes an older one retires it, recorded as its own change;
  # nothing is deleted.
  def archive_superseded_notes(page)
    return unless page.note?

    superseded = page.links.supersedes.resolved.select(:target_id)
    account.memories.active.note.where(id: superseded).find_each do |note|
      archive = account.memory_changes.create!(origin:, submitted_by:, memory: note, kind: :archive,
        status: :applied, markdown: note.body, decision_reason: "Superseded by [[#{page.slug}]]"
      )
      note.update!(status: :archived, applying_change: archive)
    end
  end

  def monotonic_now
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
