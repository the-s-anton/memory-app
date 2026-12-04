# Skills matching a search, beside the pages it finds: skills holding every query word
# (prefix-matched, accents ignored; name first, then description, then body) and skills whose
# closest passage is near the query in meaning, fused by reciprocal rank. An exact name comes
# first. Each list reads its best CANDIDATE_LIMIT skills, so the fused order holds up in an
# account with many skills. There is no reranker call: it would add a second model call to
# every search for 3 results. A stricter distance than pages' keeps unrelated skills out.
class Skill::Search
  RESULT_LIMIT = 3
  # Cosine distance past which a skill is unrelated to the query. A starting value, to tune
  # against real questions; pages use Memory::SEMANTIC_MAX_DISTANCE inside a longer ranking.
  SEMANTIC_MAX_DISTANCE = 0.6
  QUERY_TERMS_SQL = <<~SQL.squish
    SELECT unnest(tsvector_to_array(to_tsvector(:dictionary, unaccent(:query))))
  SQL
  TERMS_MATCH_SQL = "skills.search_document @@ to_tsquery(:dictionary, :terms)"
  TERMS_RANK_SQL = "ts_rank(skills.search_document, to_tsquery(:dictionary, :terms)) DESC"

  def initialize(skills, query, semantic: true)
    @skills = skills
    @query = query.to_s.squish.first(Memory::QUERY_LENGTH_LIMIT)
    @semantic = semantic
  end

  def skills
    @found ||= @query.empty? ? [] : found
  end

  private
  def found
    exact_ids = @skills.where(name: Skill.normalize_value_for(:name, @query)).pluck(:id)
    ids = (exact_ids + fused([ keyword_ids, semantic_ids ])).uniq.first(RESULT_LIMIT)
    @skills.where(id: ids).index_by(&:id).values_at(*ids).compact
  end

  def keyword_ids
    terms = Skill.connection.select_values(sql(QUERY_TERMS_SQL))
    return [] if terms.empty?

    terms = terms.map { |term| "'#{term.gsub("'", "''")}':*" }.join(" & ")
    @skills.where(sql(TERMS_MATCH_SQL, terms:)).order(Arel.sql(sql(TERMS_RANK_SQL, terms:)), :id)
      .limit(Memory::CANDIDATE_LIMIT).pluck(:id)
  end

  # Skills ordered by their closest passage, found through the passages' HNSW index filtered to
  # the searched accounts, as page search does. The query's vector comes from the cache when
  # the page search just embedded it, so this costs no second provider call.
  def semantic_ids
    return [] unless @semantic

    account_ids = @skills.where_values_hash.fetch("account_id")
    vector = Memory.query_vector(@query, account_ids:)
    chunks = Memory.with_iterative_index_scan do
      Skill::Chunk.where(account_id: account_ids)
        .select(:skill_id).nearest_neighbors(:embedding, vector, distance: "cosine")
        .limit(Memory::CHUNK_CANDIDATE_LIMIT).to_a
    end
    chunks.select { |chunk| chunk.neighbor_distance <= SEMANTIC_MAX_DISTANCE }
      .sort_by(&:neighbor_distance).map(&:skill_id).uniq.first(Memory::CANDIDATE_LIMIT)
  rescue RubyLLM::Error, RubyLLM::ConfigurationError, Faraday::Error => error
    Rails.logger.warn("Skill search fell back to keywords: #{error.class}: #{error.message}")
    []
  end

  def fused(lists)
    scores = lists.each_with_object(Hash.new(0.0)) do |ids, totals|
      ids.each.with_index(1) { |id, rank| totals[id] += 1.0 / (Memory::FUSION_CONSTANT + rank) }
    end
    scores.sort_by { |_, score| -score }.map(&:first)
  end

  def sql(fragment, **binds)
    Skill.sanitize_sql_array([
      fragment,
      {
        query: @query,
        dictionary: Memory::SEARCH_DICTIONARY,
        **binds
      }
    ]
                            )
  end
end
