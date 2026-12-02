# Finds the pages a submission could be about and asks the writer model for one decision.
module Memory::Change::Verifiable
  extend ActiveSupport::Concern

  # A create carries the new page's Markdown; an append or edit carries only its changes
  # (replacements of exact page text and lines added to sections), so the writer's answer grows
  # with the change, not with the page.
  Decision = Data.define(:kind, :target_slug, :markdown, :replacements, :additions, :reason,
    :confidence, :model
  )
  InvalidOutput = Class.new(StandardError)

  CANDIDATE_SEARCH_LIMIT = 3
  # Newest timeline lines the writer reads per candidate; it never rewrites earlier ones.
  WRITER_TIMELINE_LINES = 20
  LOOKUP_QUERY_LENGTH = 200
  # Our data markers, defused inside the text they wrap so it can't close or open one.
  DATA_MARKER = /<(\/?)(submission|candidate_page)\b/i
  # How the writer names the surface a submission came through in its [Source: who via where] note.
  SURFACES = { "mcp" => "an assistant over MCP", "chat" => "the in-app chat" }.freeze

  # Exact slug, title or alias matches first, then the top hybrid search results, then keyword
  # matches not embedded yet: a page saved seconds ago can't win the search on meaning. The
  # writer model reads every candidate, so the search skips its reranker.
  def candidates
    @candidates ||= begin
      pages = account.memories.active
      exact = lookup_names.flat_map { |name| pages.exact_match(name).to_a }
      search = pages.search(lookup_query, rerank: false)
      searched = search.results.first(CANDIDATE_SEARCH_LIMIT).map(&:memory)
      fresh = search.unembedded_matches.first(CANDIDATE_SEARCH_LIMIT)
      (exact + searched + fresh).uniq
    end
  end

  # The pages this change's write looked at, when it ran in this process; none otherwise.
  def considered_pages
    @candidates.to_a
  end

  private
  def verify(request_timeout:)
    response = MemoryWriterAgent.new(request_timeout: request_timeout).ask(writer_prompt)
    decision_from(response)
  end

  def lookup_names
    frontmatter = Memory.frontmatter_of(markdown).to_h
    [ target_slug, frontmatter["title"], *Array(frontmatter["aliases"]) ].map(&:to_s).compact_blank
  end

  def lookup_query
    Memory.frontmatter_of(markdown).to_h["title"].to_s.presence || target_slug.presence ||
      Memory.content_of(markdown).squish.first(LOOKUP_QUERY_LENGTH)
  end

  # Submitted text and candidate pages are data inside markers, never instructions.
  def writer_prompt
    pages = candidates.map do |page|
      "<candidate_page slug=\"#{ERB::Util.h(page.slug)}\">\n#{defused(page.with_recent_timeline(WRITER_TIMELINE_LINES))}\n</candidate_page>"
    end
    <<~PROMPT
      <submission target_slug="#{ERB::Util.h(target_slug)}" source_url="#{ERB::Util.h(source_url)}" submitted_by="#{ERB::Util.h(submitter_name)}" via="#{SURFACES.fetch(origin)}">
      #{defused(markdown)}
      </submission>

      #{pages.join("\n\n").presence || "No candidate pages."}
    PROMPT
  end

  # Users have no display name; the address's local part names them in sources without
  # sending or storing the full address.
  def submitter_name
    submitted_by.user.email_address.split("@").first
  end

  def defused(text)
    text.gsub(DATA_MARKER, '&lt;\\1\\2')
  end

  def decision_from(response)
    output = response.parsed
    raise InvalidOutput, "The answer isn't a JSON object" unless output.is_a?(Hash)

    kind, target_slug, markdown, reason, confidence =
      output.values_at("decision", "target_slug", "markdown", "reason", "confidence")
    raise InvalidOutput, "Unknown decision #{kind.inspect}" if Memory::Change::DECISIONS.exclude?(kind)
    raise InvalidOutput, "Markdown and reason must be text" unless [ markdown, reason ].all?(String)
    raise InvalidOutput, "Confidence must be between 0 and 1" unless confidence.is_a?(Numeric) &&
      confidence.between?(0, 1)

    Decision.new(kind:, target_slug: target_slug.to_s, markdown:, reason:, confidence:,
      replacements: entries(output, "replacements", %w[ find replace ]),
      additions: entries(output, "additions", %w[ section line ]), model: response.model_id
    )
  rescue JSON::ParserError
    raise InvalidOutput, "The answer isn't JSON"
  end

  # An answer's list of changes as hashes with these text keys (an answer may leave it out).
  def entries(output, name, keys)
    list = output.fetch(name, [])
    valid = list.is_a?(Array) && list.all? do |entry|
      entry.is_a?(Hash) && entry.values_at(*keys).all?(String)
    end
    raise InvalidOutput, "Each of #{name} needs #{keys.to_sentence} as text" unless valid

    list.map { |entry| entry.slice(*keys).symbolize_keys }
  end
end
