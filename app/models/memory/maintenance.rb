# The nightly pass that keeps one account's memory clean without a person in the loop: merges
# duplicate pages, links likely duplicates and repairs links. Every page it changes is a
# Memory::Change with origin maintenance, so it passes the write rules and is versioned.
class Memory::Maintenance
  # Starting values, to tune on real data.
  NEIGHBOUR_COUNT = 5
  # Cosine distance under which a page is a likely duplicate (similarity above 0.7).
  NEIGHBOUR_MAX_DISTANCE = 0.3
  MERGE_CONFIDENCE = 0.8
  # Bounds one night's model calls per account; the rest wait for the next run.
  PAIR_CHECKS_PER_RUN = 200
  MERGE_TIMEOUT = 60
  # Our data marker, defused inside the pages it wraps so a page can't close or open one.
  DATA_MARKER = /<(\/?)(page)\b/i
  # A merged page strikes through a fact the other page replaced (GBrain marks superseded facts
  # the same way): still the same line of evidence, no longer read as current.
  STRUCK = "~~"

  Answer = Data.define(:same_subject, :confidence, :merged_markdown, :reason, :model)
  InvalidAnswer = Class.new(StandardError)

  attr_reader :account

  def initialize(account)
    @account = account
    @pair_checks = 0
  end

  # Pages changed during a run are checked again next run, and so are the pages a run didn't
  # finish because it reached PAIR_CHECKS_PER_RUN.
  def run
    started_at = Time.current
    resume_from = nil
    changed_pages.find_each(cursor: %i[ updated_at id ]) do |page|
      changed_at = page.updated_at
      check(page)
      break resume_from = changed_at if @pair_checks_exhausted
    end
    repair_links
    account.update!(memories_maintained_at: resume_from || started_at)
    account.refresh_open_pages
  end

  private
  def changed_pages
    pages = account.memories.active
    since = account.memories_maintained_at
    since ? pages.where(updated_at: since..) : pages
  end

  def check(page)
    candidates_for(page).each do |other|
      break unless page.reload.active?
      next unless other.reload.active?

      older, newer = [ page, other ].sort_by { |memory| [ memory.created_at, memory.id ] }
      compare(older, newer)
    end
  end

  # Same content, title or alias first, then the nearest neighbours by meaning, all of one kind.
  def candidates_for(page)
    others = account.memories.active.where(kind: page.kind).where.not(id: page.id)
    exact = others.where(content_digest: page.content_digest)
      .or(others.exact_match(page.title, *page.aliases))
      .partition { it.content_digest == page.content_digest }.flatten

    (exact + neighbours_of(page, others)).uniq
  end

  def neighbours_of(page, others)
    return [] unless page.embedding

    nearest = Memory.with_iterative_index_scan do
      others.nearest_neighbors(:embedding, page.embedding, distance: "cosine")
        .first(NEIGHBOUR_COUNT)
    end
    nearest.sort_by(&:neighbor_distance)
      .select { |other| other.neighbor_distance <= NEIGHBOUR_MAX_DISTANCE }
  end

  def compare(older, newer)
    if same_content?(older, newer)
      if merge(newer, into: older, markdown: older.body,
        reason: "Same content as [[#{older.slug}]]"
      )
        record(older, newer, :merged, "Same content")
      end
    elsif decisions.decided?(older, newer)
      nil
    elsif @pair_checks < PAIR_CHECKS_PER_RUN
      @pair_checks += 1
      decide(older, newer, ask(older, newer))
    else
      @pair_checks_exhausted = true
    end
  rescue InvalidAnswer, Memory::Change::StalePage => error
    pair = "#{older.slug} and #{newer.slug}"
    Rails.logger.info("Maintenance left #{pair} as they are: #{error.message}")
  end

  # Identical text merges without the model, unless it's empty or the pages are people or
  # companies without a shared identifier: two people can share a one-line page.
  def same_content?(older, newer)
    older.content_digest == newer.content_digest && older.content.present? &&
      older.mergeable_with?(newer)
  end

  # The model says whether they're one subject; people and companies also need a shared identifier.
  def decide(older, newer, answer)
    if !answer.same_subject
      record(older, newer, :distinct, answer.reason)
    elsif answer.confidence >= MERGE_CONFIDENCE && older.mergeable_with?(newer)
      merged = merge(newer, into: older, markdown: answer.merged_markdown, reason: answer.reason,
        confidence: answer.confidence, model: answer.model
      )
      record(older, newer, :merged, answer.reason) if merged
    elsif link(newer, older, answer.reason)
      record(older, newer, :related, answer.reason)
    end
  end

  def ask(older, newer)
    response = MemoryMergerAgent.new(request_timeout: MERGE_TIMEOUT).ask(prompt_for(older, newer))
    answer_from(response)
  rescue *Memory::Change::PROVIDER_ERRORS
    raise
  rescue RubyLLM::Error => error
    raise InvalidAnswer, "the merge model failed (#{error.class})"
  end

  def prompt_for(*pages)
    pages.map do |page|
      body = page.with_recent_timeline(Memory::Change::WRITER_TIMELINE_LINES)
        .gsub(DATA_MARKER, '&lt;\\1\\2')
      updated = page.updated_at.to_date.iso8601
      "<page slug=\"#{ERB::Util.h(page.slug)}\" updated=\"#{updated}\">\n#{body}\n</page>"
    end.join("\n\n")
  end

  def answer_from(response)
    output = response.parsed
    raise InvalidAnswer, "the answer isn't a JSON object" unless output.is_a?(Hash)

    same_subject, confidence, merged_markdown, reason =
      output.values_at("same_subject", "confidence", "merged_markdown", "reason")
    raise InvalidAnswer, "same_subject must be true or false" unless same_subject.in?([
      true,
      false
    ]
                                                                                     )
    raise InvalidAnswer, "the merged page and reason must be text" unless [
      merged_markdown,
      reason
    ].all?(String)
    raise InvalidAnswer, "the reason is empty" if reason.blank?
    raise InvalidAnswer, "confidence must be between 0 and 1" unless confidence.is_a?(Numeric) &&
      confidence.between?(0, 1)

    Answer.new(same_subject:, confidence:, merged_markdown:, reason:, model: response.model_id)
  rescue JSON::ParserError
    raise InvalidAnswer, "the answer isn't JSON"
  end

  # Submitted through the write pipeline; true once the duplicate is archived into the survivor.
  def merge(duplicate, into:, markdown:, reason:, confidence: nil, model: nil)
    markdown = Memory.merged_markdown(markdown, survivor: into, duplicate:)
    raise InvalidAnswer, "the merged page is empty" if Memory.content_of(markdown).blank?

    dropped = [ into, duplicate ].flat_map { |page| evidence_lines(page.body) } -
      evidence_lines(markdown)
    raise InvalidAnswer, "the merged page drops evidence: #{dropped.first.strip}" if dropped.any?

    seen_digests = [ into.content_digest, duplicate.content_digest ]
    Memory.transaction do
      next false unless [ into, duplicate ].each(&:lock!).map(&:content_digest) == seen_digests

      change = account.memory_changes.create!(origin: :maintenance, kind: :merge,
        target_slug: into.slug, markdown:, decision_reason: reason, confidence:, model:
      )
      change.apply
      duplicate.merge_into(into, origin: :maintenance) if change.applied?
      change.applied?
    end
  end

  # Every Facts and Timeline line of both pages, which a merge must keep word for word, struck
  # through or not.
  def evidence_lines(markdown)
    Memory.list_items_under(markdown, Memory::FACTS_HEADING, Memory::TIMELINE_HEADING)
      .map { |line| line.delete(STRUCK) }
  end

  # True once the pages are linked, so a rejected edit leaves the pair to be checked again.
  def link(newer, older, reason)
    return true if Memory::Link.related_to.where(source: newer, target: older)
      .or(Memory::Link.related_to.where(source: older, target: newer)).exists?

    change = account.memory_changes.create!(origin: :maintenance, kind: :edit,
      target_slug: newer.slug,
      markdown: Memory.with_relation(newer.body, Memory::Link::RELATIONS[:related_to], older.slug),
      decision_reason: "Kept apart from [[#{older.slug}]]: #{reason}"
    )
    change.apply
    change.applied?
  end

  def record(older, newer, outcome, reason)
    decisions.record(older, newer, outcome:, reason:)
  end

  def decisions
    account.memory_pair_decisions
  end

  # Links still waiting for their page, or pointing at a merged page, resolve to the page now there.
  def repair_links
    stale = Memory::Link.where(account:)
    stale = stale.unresolved.or(stale.where(target: account.memories.merged))

    account.memories.resolve_slugs(stale.distinct.pluck(:target_slug)).each do |slug, target_id|
      stale.where(target_slug: slug).where.not(source_id: target_id).update_all(target_id:)
    end
  end
end
