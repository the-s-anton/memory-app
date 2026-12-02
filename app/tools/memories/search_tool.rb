# ChatGPT's standard `search` (deep research and company knowledge call it by this name): hybrid
# search across the accounts a connection reaches, each result with an id for fetch, a title and
# a citable url, plus where it lives and why it matched.
class Memories::SearchTool < ApplicationTool
  tool_name "search"
  title "Search memory"
  description <<~TEXT.squish
    Search memory before answering about people, companies, projects or earlier decisions: hybrid
    keyword and semantic search across every account this connection reaches, best first, up to
    #{Memory::RESULT_LIMIT} pages, each with a snippet, how it matched and its linked pages. Open
    a result with fetch and its id.
  TEXT
  input_schema(
    properties: {
      query: {
        type: "string",
        maxLength: Memory::QUERY_LENGTH_LIMIT,
        description: "Words or a question, such as a name, a project or what was decided"
      },
      account: {
        type: "string",
        description: "One account's name, to search only that account; omit for all"
      }
    },
    required: %w[ query ]
  )
  output_schema(
    type: "object",
    properties: {
      results: {
        type: "array",
        items: {
          type: "object",
          properties: {
            id: { type: "string" },
            title: { type: "string" },
            url: { type: "string" },
            slug: { type: "string" },
            kind: { type: "string" },
            account: { type: "string" },
            match: { type: "string" },
            snippet: { type: "string" },
            updated_at: { type: "string" },
            links: { type: "array" }
          },
          required: %w[ id title url ]
        }
      },
      keyword_only: { type: "boolean" },
      hint: { type: "string", description: "What to do next" }
    },
    required: %w[ results ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    # One ranking across the accounts, so the best page wins wherever it lives.
    def respond(memberships:, url_options:, assistant:, query:, **)
      accounts = memberships.map(&:account).index_by(&:id)
      search = Memory.where(account: accounts.values).search(query)
      results = search.results.map do |result|
        result_fields(result, accounts.fetch(result.memory.account_id), url_options)
      end
      count_usage(memberships, assistant, searches: 1, missed_searches: results.empty? ? 1 : 0)

      hint = hint_for(results, many_accounts: accounts.many?)
      lines = results.each_with_index.map { |result, position| result_text(result, position) }
      lines.unshift("No pages match #{query.inspect}.") if results.empty?
      if search.keyword_only?
        lines.push("Semantic search was unavailable; these are keyword matches only.")
      end
      reply([ *lines, hint ].join("\n\n"),
        { results:, keyword_only: search.keyword_only?, hint: }
      )
    end

    def hint_for(results, many_accounts:)
      if results.empty?
        "Nothing matched. Try fewer or other words, or a person's other name; memories_index " \
          "lists the newest pages."
      elsif results.size >= Memory::RESULT_LIMIT
        "Showing the best #{results.size}. If what you need isn't here, search again with more " \
          "specific words#{" or pass account to search one account" if many_accounts}."
      else
        "Open the pages you need with fetch and a result's id, and cite them by slug."
      end
    end

    def result_fields(result, account, url_options)
      memory = result.memory
      {
        id: memory.id,
        title: memory.title,
        url: page_url(memory, url_options),
        slug: memory.slug,
        kind: memory.kind,
        account: account.name,
        match: result.match,
        snippet: highlighted(result.snippet),
        updated_at: memory.updated_at.iso8601,
        links: result.neighbours.map do |neighbour|
          {
            relation: neighbour.relation,
            direction: neighbour.direction.to_s,
            slug: neighbour.memory.slug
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
        "#{position + 1}. #{result[:slug]} · #{result[:kind]} · #{result[:title]} · " \
          "#{result[:account]} (#{result[:match]} match, " \
          "updated #{result[:updated_at].first(10)}, id #{result[:id]})",
        wrap(:memory_snippet, result[:snippet], slug: result[:slug]),
        ("Links: #{links.join(", ")}" if links.any?)
      ].compact.join("\n")
    end
  end
end
