# Finds the pages a submission could be about and asks the writer model for one decision.
module Memory::Change::Verifiable
  extend ActiveSupport::Concern

  Decision = Data.define(:kind, :target_slug, :markdown, :reason, :confidence, :model)
  InvalidOutput = Class.new(StandardError)

  CANDIDATE_SEARCH_LIMIT = 3
  LOOKUP_QUERY_LENGTH = 200

  # Exact slug, title or alias matches first, then the top hybrid search results.
  def candidates
    @candidates ||= begin
      pages = account.memories.active
      exact = lookup_names.flat_map { |name| pages.exact_match(name).to_a }
      searched = pages.search(lookup_query).results.first(CANDIDATE_SEARCH_LIMIT).map(&:memory)
      (exact + searched).uniq
    end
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
      "<candidate_page slug=\"#{page.slug}\">\n#{page.body}\n</candidate_page>"
    end
    <<~PROMPT
      <submission target_slug="#{target_slug}" source_url="#{source_url}">
      #{markdown}
      </submission>

      #{pages.join("\n\n").presence || "No candidate pages."}
    PROMPT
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
      model: response.model_id
    )
  rescue JSON::ParserError
    raise InvalidOutput, "The answer isn't JSON"
  end
end
