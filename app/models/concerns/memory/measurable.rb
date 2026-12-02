# How much a page holds and how often assistants read it, kept on the page itself so analytics
# never parse bodies or count reads while they are shown.
module Memory::Measurable
  extend ActiveSupport::Concern

  # A page no change has touched for this long is shown as stale.
  STALE_AFTER = 90.days
  LINKED_SOURCE = %r{\]\(https?://[^\s)]+\)}
  SUPERSEDED = /#{Regexp.escape(Memory::Maintenance::STRUCK)}.+#{Regexp.escape(Memory::Maintenance::STRUCK)}/

  included do
    scope :stale, -> { where(updated_at: ...STALE_AFTER.ago) }
    scope :most_read, -> { where(reads_count: 1..).order(reads_count: :desc, id: :desc) }

    before_save -> { assign_attributes(self.class.fact_counts(body)) }, if: :body_changed?
  end

  class_methods do
    # Every Facts and Timeline line is a fact. A struck-through one was replaced by a newer fact
    # and is kept as evidence, not counted as current; a linked one cites a page anyone can open.
    def fact_counts(markdown)
      lines = list_items_under(markdown, Memory::FACTS_HEADING, Memory::TIMELINE_HEADING)
      superseded, current = lines.partition { |line| line.match?(SUPERSEDED) }
      {
        facts_count: current.size,
        linked_facts_count: current.count { |line| line.match?(LINKED_SOURCE) },
        superseded_facts_count: superseded.size
      }
    end
  end

  # Counted in place, leaving updated_at alone: it means "last changed", not "last read".
  def record_read
    self.class.where(id:).update_all([
      "reads_count = reads_count + 1, last_read_at = ?",
      Time.current
    ]
                                    )
  end
end
