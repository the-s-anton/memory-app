class Memories::GetTool < ApplicationTool
  description <<~TEXT.squish
    One memory page by slug: its full Markdown, outgoing links, backlinks and when it last changed.
    Cite pages by slug when you use them.
  TEXT
  input_schema(
    properties: {
      slug: {
        type: "string",
        description: "The page's slug, as the index or search shows it"
      }
    },
    required: %w[ slug ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(membership:, url_options:, slug:, **)
      memory = membership.account.memories.find_by(slug: slug)
      unless memory
        return refuse("No page has the slug #{slug.inspect}. Search or read the index for slugs.")
      end

      fields = page_fields(memory, url_options)
      reply(page_text(memory, fields), fields)
    end

    def page_fields(memory, url_options)
      {
        slug: memory.slug,
        kind: memory.kind,
        title: memory.title,
        status: memory.status,
        merged_into: memory.merged_into&.slug,
        url: page_url(memory, url_options),
        updated_at: memory.updated_at.iso8601,
        markdown: memory.body,
        links: memory.links.order(:relation, :target_slug).map do |link|
          { relation: link.relation, slug: link.target_slug, resolved: link.target_id.present? }
        end,
        backlinks: memory.backlinks.includes(:source).order(:relation).map do |link|
          { relation: link.relation, slug: link.source.slug }
        end
      }
    end

    def page_text(memory, fields)
      links = fields[:links].map do |link|
        "#{link[:relation]} → #{link[:slug]}#{" (no page yet)" unless link[:resolved]}"
      end
      backlinks = fields[:backlinks].map { |link| "#{link[:slug]} #{link[:relation]} this page" }
      merged = ", merged into #{fields[:merged_into]}" if fields[:merged_into]
      [
        "#{memory.slug} · #{memory.kind} · #{memory.title} " \
          "(updated #{fields[:updated_at].first(10)})",
        ("Archived#{merged}." if memory.archived?),
        wrap(:memory_page, memory.body, slug: memory.slug),
        ("Links: #{links.join(", ")}" if links.any?),
        ("Backlinks: #{backlinks.join(", ")}" if backlinks.any?)
      ].compact.join("\n\n")
    end
  end
end
