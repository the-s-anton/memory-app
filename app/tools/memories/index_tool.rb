class Memories::IndexTool < ApplicationTool
  description <<~TEXT.squish
    Without a query: the map of this account's memory, one `slug · kind · title · summary` line per
    page, newest first. With a query: hybrid keyword and semantic search returning up to
    #{Memory::RESULT_LIMIT} pages with a snippet, how each matched, and their linked pages.
    Read the index first; search before answering about people, companies or projects.
  TEXT
  input_schema(
    properties: {
      query: {
        type: "string",
        maxLength: Memory::QUERY_LENGTH_LIMIT,
        description: "Words or a question to search for; omit for the index"
      }
    }
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(membership:, url_options:, query: nil, **)
      if query.to_s.strip.empty?
        index_of(membership.account)
      else
        search(membership.account, query, url_options)
      end
    end

    def index_of(account)
      index = Memory.index_for(account)
      text = index.empty? ? "This account's memory has no pages yet." : wrap(:memory_index, index)
      reply(text, { index: index })
    end

    def search(account, query, url_options)
      search = account.memories.search(query)
      results = search.results.map { |result| result_fields(result, url_options) }

      lines = results.each_with_index.map { |result, position| result_text(result, position) }
      lines.unshift("No pages match #{query.inspect}.") if results.empty?
      if search.keyword_only?
        lines.push("Semantic search was unavailable; these are keyword matches only.")
      end
      reply(lines.join("\n\n"),
        { query: search.query, keyword_only: search.keyword_only?, results: results }
      )
    end

    def result_fields(result, url_options)
      memory = result.memory
      {
        slug: memory.slug,
        kind: memory.kind,
        title: memory.title,
        summary: memory.summary,
        match: result.match,
        snippet: highlighted(result.snippet),
        url: page_url(memory, url_options),
        updated_at: memory.updated_at.iso8601,
        links: result.neighbours.map do |neighbour|
          {
            relation: neighbour.relation,
            direction: neighbour.direction.to_s,
            slug: neighbour.memory.slug,
            title: neighbour.memory.title
          }
        end
      }
    end

    def result_text(result, position)
      links = result[:links].map do |link|
        arrow = link[:direction] == "outgoing" ? "→" : "←"
        "#{link[:relation]} #{arrow} #{link[:slug]}"
      end
      [
        "#{position + 1}. #{result[:slug]} · #{result[:kind]} · #{result[:title]} " \
          "(#{result[:match]} match, updated #{result[:updated_at].first(10)})",
        wrap(:memory_snippet, result[:snippet], slug: result[:slug]),
        ("Links: #{links.join(", ")}" if links.any?)
      ].compact.join("\n")
    end
  end
end
