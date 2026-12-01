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
      },
      account: {
        type: "string",
        description: "The account's name or id, when more than one account has this slug"
      }
    },
    required: %w[ slug ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, url_options:, slug:, **)
      memories = Memory.where(account_id: memberships.map(&:account_id), slug: slug).to_a

      if memories.empty?
        refuse("No page has the slug #{slug.inspect}. Search or read the index for slugs.")
      elsif memories.many?
        holders = memberships.select do |membership|
          membership.account_id.in?(memories.map(&:account_id))
        end
        refuse("#{account_names(holders)} each have a page #{slug.inspect}. " \
          "Pass `account` to choose one."
              )
      else
        memory = memories.sole
        account = memberships.find do |membership|
          membership.account_id == memory.account_id
        end.account
        fields = page_fields(memory, account, url_options)
        reply(page_text(memory, fields), fields)
      end
    end

    def page_fields(memory, account, url_options)
      {
        slug: memory.slug,
        kind: memory.kind,
        title: memory.title,
        account: account_fields(account),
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
        "#{memory.slug} · #{memory.kind} · #{memory.title} · #{fields.dig(:account, :name)} " \
          "(updated #{fields[:updated_at].first(10)})",
        ("Archived#{merged}." if memory.archived?),
        wrap(:memory_page, memory.body, slug: memory.slug),
        ("Links: #{links.join(", ")}" if links.any?),
        ("Backlinks: #{backlinks.join(", ")}" if backlinks.any?)
      ].compact.join("\n\n")
    end
  end
end
