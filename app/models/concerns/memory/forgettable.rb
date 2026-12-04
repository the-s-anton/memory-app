# Forgetting removes a fact, or a whole page, from everywhere memory keeps it: the page, the
# duplicates merged into it, its earlier versions, the changes that wrote it and its search
# chunks. A contentless forget change stays behind, so the activity log shows that something was
# forgotten, by whom and when, without saying what. Forgetting is deterministic: no model reads
# the text, and the page's append-only timeline gives way.
module Memory::Forgettable
  extend ActiveSupport::Concern

  # Shorter text would match too much of a page.
  FORGET_TEXT_MINIMUM = 3
  # A forgotten change's Markdown afterwards; the column is required.
  FORGOTTEN = "(forgotten)"
  # Lines with structure (list items, headings, table rows, frontmatter keys) go whole; prose
  # loses only its sentences that hold the text.
  STRUCTURED_LINE = /\A\s*(?:[-*+]\s|\d+[.)]\s|#|\||[[:alnum:]_-]+:\s)/
  SENTENCE_BREAK = /(?<=[.!?])\s+(?=\S)/

  class_methods do
    def containing(text)
      where("body ILIKE ?", "%#{sanitize_sql_like(text)}%")
    end

    # The Markdown without the lines and sentences that hold the text (any case).
    def without_text(markdown, text)
      markdown.lines.filter_map do |line|
        next line unless line.downcase.include?(text.downcase)
        next if line.match?(STRUCTURED_LINE)

        kept = line.split(SENTENCE_BREAK).reject { it.downcase.include?(text.downcase) }.join(" ")
        "#{kept.rstrip}#{"\n" if line.end_with?("\n")}" unless kept.blank?
      end.join
    end
  end

  # Forgetting works line by line, so text across lines never counts as on the page.
  def contains_text?(text)
    !text.include?("\n") && body.downcase.include?(text.downcase)
  end

  def title_contains?(text)
    title.downcase.include?(text.downcase)
  end

  # Forgets the page and its history. Returns the forget change.
  def forget(by:, origin:)
    pages = [ self, *merged_duplicates ]
    transaction do
      account.memory_changes.where(memory_id: nil, target_slug: pages.map(&:slug))
        .update_all(markdown: FORGOTTEN, decision_reason: nil)
      merged_duplicates.each(&:destroy!)
      destroy!
      Memory::NameWord.forget_unused(account, pages.flat_map { [ it.title, *it.aliases ] })
      record_forgetting(by:, origin:, memory: nil, reason: "Forgot a page and its history").tap do
        # The pages' changes went with them in one delete, past the counter cache.
        Account.reset_counters(account.id, :memory_changes)
      end
    end
  end

  # Forgets one fact: the text as it appears on the page. Returns the forget change.
  def forget_text(text, by:, origin:)
    if title_contains?(text)
      raise ArgumentError,
        "The title holds the text; forget the page instead"
    end

    pages = [ self, *merged_duplicates ]
    transaction do
      change = record_forgetting(by:, origin:, memory: self,
        reason: "Forgot a fact, here and in the page's history"
      )
      pages.each do |page|
        next unless page.contains_text?(text)

        page.update!(body: self.class.without_text(page.body, text), applying_change: change)
      end
      purge_history(pages, text)
      Memory::NameWord.forget_unused(account, [ text ])
      change
    end
  end

  private
  def merged_duplicates
    account.memories.where(merged_into: self)
  end

  def record_forgetting(by:, origin:, memory:, reason:)
    account.memory_changes.create!(origin:, submitted_by: by, memory:, kind: :forget,
      status: :applied, markdown: FORGOTTEN, decision_reason: reason
    )
  end

  def purge_history(pages, text)
    pattern = "%#{self.class.sanitize_sql_like(text)}%"
    Memory::Version.where(memory: pages).where("body ILIKE ?", pattern).find_each do |version|
      version.update_columns(body: self.class.without_text(version.body, text))
    end
    # Changes to these pages, and submissions that never reached a page (a pending one would
    # write the text back).
    account.memory_changes.where(memory: [ *pages, nil ])
      .where("markdown ILIKE :pattern OR decision_reason ILIKE :pattern", pattern:)
      .find_each do |change|
      held = change.markdown.match?(/#{Regexp.escape(text)}/i)
      change.update_columns(
        markdown: self.class.without_text(change.markdown, text).presence || FORGOTTEN,
        # The submission's link is where the fact came from, shown under Sources and exported.
        source_url: (held ? nil : change.source_url),
        decision_reason: change.decision_reason && self.class.without_text(change.decision_reason,
          text
        )
      )
    end
    # The page's next embedding rebuilds its chunks; until then none may still hold the text.
    Memory::Chunk.where(memory: pages).where("content ILIKE ?", pattern).delete_all
  end
end
