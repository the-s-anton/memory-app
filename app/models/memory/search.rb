# One hybrid search: pg_search and pgvector candidates fused by reciprocal rank.
class Memory::Search
  Result = Data.define(:memory, :match, :snippet, :neighbours)
  Neighbour = Data.define(:relation, :memory, :direction)
  HIGHLIGHT_SQL = <<~SQL.squish
    SELECT page.id, ts_headline(:dictionary, page.content, to_tsquery(:dictionary, :query), :options)
    FROM unnest(ARRAY[:ids]::uuid[], ARRAY[:contents]::text[]) AS page(id, content)
  SQL

  attr_reader :query

  def initialize(memories, query)
    @memories = memories
    @query = query.to_s.squish.first(Memory::QUERY_LENGTH_LIMIT)
  end

  def results
    @results ||= query.empty? ? [] : fused_results
  end

  # True when the embedding provider failed and only keyword matches were searched.
  def keyword_only?
    results
    @keyword_only
  end

  private
  def fused_results
    keyword_ids = keyword_candidate_ids
    semantic_ids = semantic_candidate_ids
    exact_ids = @memories.exact_match(query).pluck(:id)
    fused_ids = fusion_scores(keyword_ids, semantic_ids).sort_by { |_, score| -score }.map(&:first)
    ranked_ids = (exact_ids + fused_ids).uniq.first(Memory::RESULT_LIMIT)

    pages = with_neighbours(@memories.where(id: ranked_ids)).index_by(&:id)
    highlights = highlights_for(pages.values_at(*(ranked_ids & keyword_ids)))

    ranked_ids.map do |id|
      memory = pages.fetch(id)
      Result.new(
        memory: memory,
        match: match_for(id, exact_ids, keyword_ids, semantic_ids),
        snippet: highlights.fetch(id) { memory.search_snippet },
        neighbours: neighbours_of(memory)
      )
    end
  end

  def keyword_candidate_ids
    @memories.keyword_search(query).limit(Memory::CANDIDATE_LIMIT).pluck(:id)
  end

  def semantic_candidate_ids
    @keyword_only = false
    vector = Memory.embedding_for(query, timeout: Memory::QUERY_EMBEDDING_TIMEOUT).vector
    nearest = @memories.nearest_neighbors(:embedding, vector, distance: "cosine")
    nearest.limit(Memory::CANDIDATE_LIMIT).select(:id).to_a
      .select { |memory| memory.neighbor_distance <= Memory::SEMANTIC_MAX_DISTANCE }
      .map(&:id)
  rescue RubyLLM::Error, RubyLLM::ConfigurationError, Faraday::Error => error
    Rails.logger.warn("Memory search fell back to keywords: #{error.class}: #{error.message}")
    @keyword_only = true
    []
  end

  def fusion_scores(*ranked_lists)
    ranked_lists.each_with_object(Hash.new(0.0)) do |ids, scores|
      ids.each.with_index(1) { |id, rank| scores[id] += 1.0 / (Memory::FUSION_CONSTANT + rank) }
    end
  end

  def with_neighbours(pages)
    pages.includes(links: :target, backlinks: :source)
  end

  # Postgres marks the query's words (stemmed, prefix-matched) in the page without its frontmatter.
  def highlights_for(pages)
    return {} if pages.empty?

    binds = {
      ids: pages.map(&:id),
      contents: pages.map do |page|
        page.content.delete(Memory::HIGHLIGHT_START + Memory::HIGHLIGHT_STOP)
      end,
      query: highlight_query,
      dictionary: Memory::SEARCH_DICTIONARY,
      options: Memory::HIGHLIGHT_OPTIONS
    }
    rows = Memory.connection.select_rows(Memory.sanitize_sql_array([ HIGHLIGHT_SQL, binds ]))
    rows.to_h { |id, headline| [ id, headline.gsub(Memory::HIGHLIGHT_STOP + Memory::HIGHLIGHT_START, "").squish ] }
  end

  # Any of the query's words as a prefix, quoted the way pg_search quotes them.
  def highlight_query
    terms = query.split.map { |term| term.delete("'\\:") }.compact_blank
    terms.map { |term| "'#{term}':*" }.join(" | ")
  end

  def match_for(id, exact_ids, keyword_ids, semantic_ids)
    if exact_ids.include?(id) then "exact"
    elsif keyword_ids.include?(id) && semantic_ids.include?(id) then "both"
    elsif keyword_ids.include?(id) then "keyword"
    else "semantic"
    end
  end

  def neighbours_of(memory)
    outgoing = memory.links.select(&:target).map do |link|
      Neighbour.new(link.relation, link.target, :outgoing)
    end
    incoming = memory.backlinks.map do |link|
      Neighbour.new(link.relation, link.source, :incoming)
    end
    outgoing + incoming
  end
end
