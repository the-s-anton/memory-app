class Memories::IndexTool < ApplicationTool
  # Newest pages per account in the index an assistant reads; the rest are a search away. About
  # 40 tokens a line, so an index costs an assistant at most a few thousand tokens per account.
  LINES = 100

  description <<~TEXT.squish
    With a query: hybrid keyword and semantic search across the accounts, returning up to
    #{Memory::RESULT_LIMIT} pages with their account, a snippet, how each matched, and their
    linked pages. Search before answering about people, companies or projects. Without a query:
    the newest #{LINES} pages of each account, one `slug · kind · title · summary` line each.
  TEXT
  input_schema(
    properties: {
      query: {
        type: "string",
        maxLength: Memory::QUERY_LENGTH_LIMIT,
        description: "Words or a question to search for; omit for the index"
      },
      account: {
        type: "string",
        description: "One account's name or id, to read or search only that account; omit for all"
      }
    }
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, url_options:, assistant:, query: nil, **)
      if query.to_s.strip.empty?
        index_of(memberships.map(&:account))
      else
        search(memberships.map(&:account), query, url_options).tap do |response|
          missed = response.structured_content[:results].empty? ? 1 : 0
          count_usage(memberships, assistant, searches: 1, missed_searches: missed)
        end
      end
    end

    def index_of(accounts)
      indexes = accounts.map do |account|
        account_fields(account).merge(index: Memory.index_for(account, limit: LINES),
          pages: account.memories_count
        )
      end
      text = indexes.map do |index|
        if index[:index].empty?
          "#{index[:name]} has no pages yet."
        else
          [
            wrap(:memory_index, index[:index], account: index[:name]),
            (if index[:pages] > LINES
               "Showing the newest #{LINES} of #{index[:pages]} pages. Search with a query to " \
                "find the others."
             end)
          ].compact.join("\n")
        end
      end
      reply(text.join("\n\n"), { accounts: indexes })
    end

    # One ranking across the accounts, so the best page wins wherever it lives.
    def search(accounts, query, url_options)
      search = Memory.where(account: accounts).search(query)
      accounts = accounts.index_by(&:id)
      results = search.results.map do |result|
        result_fields(result, accounts.fetch(result.memory.account_id), url_options)
      end

      lines = results.each_with_index.map { |result, position| result_text(result, position) }
      lines.unshift("No pages match #{query.inspect}.") if results.empty?
      if search.keyword_only?
        lines.push("Semantic search was unavailable; these are keyword matches only.")
      end
      reply(lines.join("\n\n"),
        { query: search.query, keyword_only: search.keyword_only?, results: results }
      )
    end

    def result_fields(result, account, url_options)
      memory = result.memory
      {
        slug: memory.slug,
        kind: memory.kind,
        title: memory.title,
        account: account_fields(account),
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
        "#{position + 1}. #{result[:slug]} · #{result[:kind]} · #{result[:title]} · " \
          "#{result.dig(:account, :name)} " \
          "(#{result[:match]} match, updated #{result[:updated_at].first(10)})",
        wrap(:memory_snippet, result[:snippet], slug: result[:slug]),
        ("Links: #{links.join(", ")}" if links.any?)
      ].compact.join("\n")
    end
  end
end
