# ChatGPT's standard `fetch` (deep research and company knowledge call it by this name): one page
# by the id search returns, or by its slug, as id, title, text, url and metadata.
class Memories::FetchTool < ApplicationTool
  # Timeline lines shown a call: the newest, then earlier ones a timeline_cursor at a time.
  TIMELINE_LINES = 50
  TIMELINE_CURSOR = /\A\d+\z/

  tool_name "fetch"
  title "Open a memory page"
  description <<~TEXT.squish
    Open one memory page by the id search returns, or by its slug: its full Markdown, links,
    backlinks and when it last changed. Read the page before relying on it and cite it by slug.
    A long timeline shows #{TIMELINE_LINES} lines a call, newest first; pass next_timeline_cursor
    back as timeline_cursor for earlier ones.
  TEXT
  input_schema(
    properties: {
      id: { type: "string", description: "The page's id from search, or its slug" },
      timeline_cursor: {
        type: "string",
        description: "The next_timeline_cursor of an earlier fetch, for earlier timeline lines"
      },
      account: {
        type: "string",
        description: "The account's name, when a slug exists in more than one account"
      }
    },
    required: %w[ id ]
  )
  output_schema(
    type: "object",
    properties: {
      id: { type: "string" },
      title: { type: "string" },
      text: { type: "string", description: "The page's Markdown" },
      url: { type: "string" },
      metadata: {
        type: "object",
        properties: {
          slug: { type: "string" },
          kind: { type: "string" },
          account: { type: "string" },
          status: { type: "string" },
          merged_into: { type: [ "string", "null" ] },
          updated_at: { type: "string" },
          links: { type: "array" },
          backlinks: { type: "array" }
        }
      },
      next_timeline_cursor: {
        type: [ "string", "null" ], description: "Pass as timeline_cursor for earlier lines"
      },
      hint: { type: [ "string", "null" ], description: "What to do next, when anything" }
    },
    required: %w[ id title text url metadata ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, url_options:, assistant:, id:, timeline_cursor: nil, **)
      older = timeline_cursor.to_s.strip.presence
      if older && !older.match?(TIMELINE_CURSOR)
        return refuse("That timeline_cursor isn't one fetch returned. Fetch again without one.")
      end

      reached = Memory.where(account_id: memberships.map(&:account_id))
      memories = reached.where(id: id).or(reached.where(slug: id)).to_a

      if memories.empty?
        refuse("No page has the id or slug #{id.inspect}. Search for it first and use a " \
          "result's id."
              )
      elsif memories.many?
        holders = memberships.select do |membership|
          membership.account_id.in?(memories.map(&:account_id))
        end
        refuse("#{account_names(holders)} each have a page #{id.inspect}. Pass `account` with " \
          "one of those names, or use the id search returns."
              )
      else
        memory = memories.sole
        membership = memberships.find { |candidate| candidate.account_id == memory.account_id }
        if assistant
          memory.record_read
          count_usage([ membership ], assistant, reads: 1)
        end
        fields = page_fields(memory, membership.account, url_options, older&.to_i)
        reply(page_text(memory, fields), fields)
      end
    end

    # `older` counts the timeline's oldest lines still to read, so a cursor keeps pointing at the
    # same lines while new ones are added on top.
    def page_fields(memory, account, url_options, older)
      lines = memory.timeline_lines.size
      older = [ older || lines, lines ].min
      shown = memory.with_timeline_lines(TIMELINE_LINES, older:)
      earlier = older - [ older, TIMELINE_LINES ].min
      next_timeline_cursor = earlier.to_s if earlier.positive?
      metadata = {
        slug: memory.slug,
        kind: memory.kind,
        account: account.name,
        status: memory.status,
        merged_into: memory.merged_into&.slug,
        updated_at: memory.updated_at.iso8601,
        links: memory.links.order(:relation, :target_slug).map do |link|
          { relation: link.relation, slug: link.target_slug, resolved: link.target_id.present? }
        end,
        backlinks: memory.backlinks.includes(:source).order(:relation).map do |link|
          { relation: link.relation, slug: link.source.slug }
        end
      }
      {
        id: memory.id,
        title: memory.title,
        text: shown,
        url: page_url(memory, url_options),
        metadata:,
        next_timeline_cursor:,
        hint: hint_for(memory, next_timeline_cursor)
      }
    end

    def hint_for(memory, next_timeline_cursor)
      if memory.merged_into
        "This page was merged into #{memory.merged_into.slug}; fetch that page for what is current."
      elsif memory.archived?
        "This page is archived; search for the current page on the subject."
      elsif next_timeline_cursor
        "Earlier timeline lines aren't shown. If the question needs them, fetch again with " \
          "timeline_cursor #{next_timeline_cursor.inspect}."
      end
    end

    def page_text(memory, fields)
      metadata = fields[:metadata]
      links = metadata[:links].map do |link|
        "#{link[:relation]} → #{link[:slug]}#{" (no page yet)" unless link[:resolved]}"
      end
      backlinks = metadata[:backlinks].map { |link| "#{link[:slug]} #{link[:relation]} this page" }
      [
        "#{memory.slug} · #{memory.kind} · #{memory.title} · #{metadata[:account]} " \
          "(updated #{metadata[:updated_at].first(10)})",
        wrap(:memory_page, fields[:text], slug: memory.slug),
        ("Links: #{links.join(", ")}" if links.any?),
        ("Backlinks: #{backlinks.join(", ")}" if backlinks.any?),
        fields[:hint]
      ].compact.join("\n\n")
    end
  end
end
