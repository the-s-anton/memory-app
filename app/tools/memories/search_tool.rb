# ChatGPT's standard `search` (deep research and company knowledge call it by this name): hybrid
# search across the accounts a connection reaches, each result with an id for fetch, a title and
# a citable url, plus where it lives and why it matched.
class Memories::SearchTool < ApplicationTool
  # How long a search's ranking is kept for its later pages; a cursor ends with it.
  CURSOR_LIFETIME = 30.minutes
  CURSOR = /\A(?<token>[A-Za-z0-9_-]{16})\.(?<offset>\d+)\z/

  tool_name "search"
  title "Search memory"
  description <<~TEXT.squish
    Search the user's memory (their notes on people, companies, projects, plans, preferences and
    earlier decisions) before answering anything that may depend on them, and before the web or
    files: hybrid keyword and semantic search across every account this connection reaches, best first, up to
    #{Memory::RESULT_LIMIT} pages a call, each with a snippet, how it matched and its linked pages,
    plus up to #{Skill::Search::RESULT_LIMIT} matching skills (the team's steps for a task).
    Open a result with fetch and its id, and a skill with skills_get and its name. Pass
    next_cursor back as cursor for the next results.
    To list every page a question asks about ("which customers are in Berlin?"), use
    memories_index with kind and mentioning.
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
      },
      cursor: {
        type: "string",
        description: "The next_cursor of an earlier search with this query, for its next results"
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
      skills: {
        type: "array",
        description: "Skills matching the query, on the first page only; load with skills_get",
        items: {
          type: "object",
          properties: {
            name: { type: "string" },
            account: { type: "string" },
            description: { type: "string" },
            category: { type: "string" }
          },
          required: %w[ name account description ]
        }
      },
      keyword_only: { type: "boolean" },
      next_cursor: { type: [ "string", "null" ], description: "Pass as cursor for more results" },
      hint: { type: "string", description: "What to do next" }
    },
    required: %w[ results ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    # One ranking across the accounts, so the best page wins wherever it lives. A cursor pages
    # through that same ranking, kept for CURSOR_LIFETIME, with no second embedding or reranker
    # call; the pages of one search count as one search.
    def respond(memberships:, url_options:, assistant:, query:, cursor: nil, **)
      accounts = memberships.map(&:account).index_by(&:id)
      rerank = !Account::UsageDay.limit_reached?(memberships.first.user_id, :searches)
      search = Memory.where(account: accounts.values).search(query, rerank:)
      if cursor.to_s.strip.empty?
        ranking, offset, keyword_only = search.ranking, 0, search.keyword_only?
      else
        token, offset = cursor.to_s.strip.match(CURSOR)&.values_at(:token, :offset)
        kept = Rails.cache.read(cache_key(token)) if token
        unless kept && kept.values_at(:query, :memberships) ==
            [ search.query, memberships.map(&:id).sort ]
          return refuse("That cursor has expired or belongs to another search. Search again " \
            "without a cursor."
                       )
        end
        ranking, offset, keyword_only = kept[:ranking], offset.to_i, kept[:keyword_only]
      end

      results = search.results_for(ranking.drop(offset).first(Memory::RESULT_LIMIT)).map do |result|
        result_fields(result, accounts.fetch(result.memory.account_id), url_options)
      end
      skills = offset.zero? ? skill_fields(search, keyword_only, accounts) : []
      if offset.zero?
        missed = results.empty? && skills.empty?
        count_usage(memberships, assistant, searches: 1, missed_searches: missed ? 1 : 0)
      end
      next_offset = offset + Memory::RESULT_LIMIT
      if ranking.size > next_offset
        token ||= keep(ranking, search.query, memberships, keyword_only)
        next_cursor = "#{token}.#{next_offset}"
      end

      hint = hint_for(results, offset:, next_cursor:, many_accounts: accounts.many?,
        skills: skills.any?
      )
      lines = results.each_with_index.map do |result, position|
        result_text(result, offset + position)
      end
      lines.unshift("No pages match #{query.inspect}.") if results.empty? && offset.zero?
      lines.push(skills_text(skills)) if skills.any?
      lines.push("Semantic search was unavailable; these are keyword matches only.") if keyword_only
      reply([ *lines, hint ].join("\n\n"),
        { results:, skills:, keyword_only:, next_cursor:, hint: }
      )
    end

    # The skills matching the query in the same accounts. When the page search found the
    # embedding provider down, the skills are matched by keyword only rather than waiting on it
    # a second time.
    def skill_fields(search, keyword_only, accounts)
      Skill.where(account_id: accounts.keys).search(search.query, semantic: !keyword_only).skills
        .map do |skill|
          {
            name: skill.name,
            account: accounts.fetch(skill.account_id).name,
            description: Skill.catalog_description(skill.description),
            category: skill.category
          }
        end
    end

    def skills_text(skills)
      lines = skills.map do |skill|
        "- #{skill[:name]} (#{skill[:account]}): #{skill[:description]}"
      end
      "Skills that match (load one with skills_get and its name, and follow its steps):\n" +
        lines.join("\n")
    end

    def keep(ranking, query, memberships, keyword_only)
      SecureRandom.urlsafe_base64(12).tap do |token|
        Rails.cache.write(cache_key(token),
          { query:, memberships: memberships.map(&:id).sort, ranking:, keyword_only: },
          expires_in: CURSOR_LIFETIME
        )
      end
    end

    def cache_key(token)
      "memory_search/#{token}"
    end

    def hint_for(results, offset:, next_cursor:, many_accounts:, skills:)
      if results.empty? && offset.zero? && skills
        "No pages matched. If a skill above fits the task, load it with skills_get."
      elsif results.empty? && offset.zero?
        "Nothing matched. Try fewer or other words, or a person's other name; memories_index " \
          "lists the newest pages."
      elsif next_cursor
        "Showing results #{offset + 1}-#{offset + results.size}. If what you need isn't here, " \
          "search again with the same query and cursor #{next_cursor.inspect}, or with more " \
          "specific words#{" or one account" if many_accounts}."
      elsif offset.positive?
        "No more results. If what you need wasn't among them, search with other words."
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
