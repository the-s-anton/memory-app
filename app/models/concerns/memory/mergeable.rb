# A duplicate page retires into the page that absorbed it: archived with `merged_into`, its last
# state kept in a version, and every link to it pointing at its replacement.
module Memory::Mergeable
  extend ActiveSupport::Concern

  DATE = /\d{4}-\d{2}-\d{2}/

  included do
    scope :merged, -> { where.not(merged_into_id: nil) }
  end

  class_methods do
    # The frontmatter keeps the survivor's title and kind and gains every name of both pages; the
    # timeline keeps every line of both, so the merge model can't drop one.
    def merged_markdown(markdown, survivor:, duplicate:)
      names = [
        *survivor.aliases,
        duplicate.title,
        *duplicate.aliases,
        *Array(frontmatter_of(markdown).to_h["aliases"]).map(&:to_s)
      ]
      aliases = names.map(&:strip).compact_blank.uniq(&:downcase)
        .reject { |name| name.casecmp?(survivor.title) }

      merged = with_frontmatter(markdown, title: survivor.title, kind: survivor.kind,
        aliases: aliases
      )
      with_timeline(merged, newest_first([ markdown, survivor.body, duplicate.body ].flat_map do
        list_items_under(it, Memory::TIMELINE_HEADING)
      end.uniq
                                        )
      )
    end

    # Timeline lines by their date, newest first; undated lines last, each keeping its order.
    def newest_first(lines)
      lines.each_with_index.sort_by do |line, index|
        [ line[DATE].to_s, -index ]
      end.reverse.map(&:first)
    end
  end

  # Recorded as its own applied archive change, like any other archive.
  def merge_into(survivor, origin:)
    change = account.memory_changes.create!(origin:, memory: self, kind: :archive,
      status: :applied, markdown: body, decision_reason: "Merged into [[#{survivor.slug}]]"
    )
    update!(status: :archived, merged_into: survivor, applying_change: change)

    account.memories.where(merged_into: self).update_all(merged_into_id: survivor.id)
    backlinks.update_all(target_id: survivor.id)
    survivor.links.where(target: survivor).delete_all
  end
end
