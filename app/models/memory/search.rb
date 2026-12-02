# One hybrid search: keyword candidates and pages ranked by their closest chunk, fused by
# reciprocal rank, then reordered by the reranker when one is configured. Exact title, alias
# and slug matches always come first.
class Memory::Search
  Result = Data.define(:memory, :match, :snippet, :neighbours)
  Neighbour = Data.define(:relation, :memory, :direction)
  QUERY_TERMS_SQL = <<~SQL.squish
    SELECT unnest(tsvector_to_array(to_tsvector(:dictionary, unaccent(:query))))
  SQL
  # Each list filters by account on the outer query, so it reads only the searched account's
  # rows: the stored search_document through its GIN index, titles through the account index.
  TERMS_MATCH_SQL = "memories.search_document @@ to_tsquery(:dictionary, :terms)"
  TERMS_RANK_SQL = "ts_rank(memories.search_document, to_tsquery(:dictionary, :terms)) DESC"
  TITLE_SIMILARITY_SQL = "similarity(unaccent(memories.title), unaccent(:query))"
  SIMILAR_TITLE_SQL = "#{TITLE_SIMILARITY_SQL} >= :threshold"
  TERM_FLAGS_SQL = <<~SQL.squish
    ARRAY(SELECT (memories.search_document @@ to_tsquery(:dictionary, term))::int
      FROM unnest(ARRAY[:terms]::text[]) WITH ORDINALITY AS terms(term, position)
      ORDER BY position)
  SQL
  # A chunk's words, for weighing the query's rare words in each candidate's passages.
  CHUNK_WORDS_SQL = <<~SQL.squish
    CROSS JOIN LATERAL (SELECT to_tsvector(:dictionary, unaccent(memory_chunks.content)) AS words)
      AS chunk_words
  SQL
  CHUNK_TERM_WEIGHT_SQL = <<~SQL.squish
    (SELECT coalesce(sum(term.weight), 0)
      FROM unnest(ARRAY[:terms]::text[], ARRAY[:weights]::float[]) AS term(query, weight)
      WHERE chunk_words.words @@ to_tsquery(:dictionary, term.query)) DESC
  SQL
  HIGHLIGHT_SQL = <<~SQL.squish
    SELECT page.id, ts_headline(:dictionary, page.content, to_tsquery(:dictionary, :query), :options)
    FROM unnest(ARRAY[:ids]::uuid[], ARRAY[:contents]::text[]) AS page(id, content)
  SQL

  SUGGESTION_LIMIT = 8

  attr_reader :query

  def initialize(memories, query, rerank: true)
    @memories = memories
    @query = query.to_s.squish.first(Memory::QUERY_LENGTH_LIMIT)
    @rerank = rerank
  end

  # [page id, match] pairs, best first, up to RESULT_DEPTH of them. Its head is ranked as the
  # first page always was, from each list's best CANDIDATE_LIMIT pages and the reranker; the
  # deeper candidates follow in fused order, so a later page continues the first without
  # reordering it.
  def ranking
    @ranking ||= query.empty? ? [] : ranked
  end

  def results
    @results ||= results_for(ranking.first(Memory::RESULT_LIMIT))
  end

  # Results for [page id, match] pairs taken from a ranking, in their order. Pages archived or
  # forgotten since the ranking was made are left out.
  def results_for(entries)
    ids = entries.map(&:first)
    pages = with_neighbours(@memories.where(id: ids)).index_by(&:id)
    highlighted = if @keyword_ids
      ids & @keyword_ids
    else
      entries.reject { |_, match| match == "semantic" }.map(&:first)
    end
    highlights = highlights_for(pages.values_at(*highlighted).compact)

    entries.filter_map do |id, match|
      memory = pages[id] or next
      Result.new(
        memory: memory,
        match: match,
        snippet: highlights.fetch(id) { passage_snippet(id) || memory.search_snippet },
        neighbours: neighbours_of(memory)
      )
    end
  end

  # Pages for the search dialog as someone types: words matched by their start and close titles,
  # without embeddings or the reranker, so it answers in milliseconds.
  def suggestions
    return [] if query.empty?

    ids = keyword_candidate_ids.first(SUGGESTION_LIMIT)
    @memories.where(id: ids).index_by(&:id).values_at(*ids).compact
  end

  # True when the embedding provider failed and only keyword matches were searched.
  def keyword_only?
    ranking
    @keyword_only
  end

  # Pages holding the query's rarest words that have no embedding yet, best first. A page saved
  # seconds ago can't win the fused ranking until it is embedded, but the next save about its
  # subject must still find it.
  def unembedded_matches
    ranking
    return [] if @rare_term_ids.blank?

    pages = @memories.where(id: @rare_term_ids, embedding: nil).index_by(&:id)
    pages.values_at(*@rare_term_ids).compact
  end

  # True when the reranker ordered the results; false when it is off or failed.
  def reranked?
    ranking
    @reranked
  end

  private
  def ranked
    keyword_ids = keyword_candidate_ids
    term_ids = @rare_term_ids = rare_term_candidate_ids
    semantic_ids = semantic_candidate_ids
    exact_ids = @memories.exact_match(query).pluck(:id)
    lists = [ keyword_ids, term_ids, semantic_ids ]
    head = fused(lists.map { |ids| ids.first(Memory::CANDIDATE_LIMIT) })
    @keyword_ids = keyword_ids | term_ids
    ranked_ids = exact_ids + reranked(head - exact_ids)
    ranked_ids = with_linked_pages(ranked_ids) if @rerank

    (ranked_ids | fused(lists)).first(Memory::RESULT_DEPTH).map do |id|
      [ id, match_for(id, exact_ids, @keyword_ids, semantic_ids) ]
    end
  end

  def fused(lists)
    fusion_scores(*lists).sort_by { |_, score| -score }.map(&:first)
  end

  # Pages holding every query word (prefix-matched, accents ignored), best ranked first, then
  # pages whose title is close to the query, for misspelled names.
  def keyword_candidate_ids
    (every_term_candidate_ids | similar_title_candidate_ids).first(Memory::RESULT_DEPTH)
  end

  def every_term_candidate_ids
    return [] if query_terms.empty?

    terms = query_terms.map { |term| prefix_term(term) }.join(" & ")
    @memories.where(sql(TERMS_MATCH_SQL, terms:))
      .order(Arel.sql(sql(TERMS_RANK_SQL, terms:)), :id)
      .limit(Memory::RESULT_DEPTH).pluck(:id)
  end

  def similar_title_candidate_ids
    @memories.where(sql(SIMILAR_TITLE_SQL, threshold: Memory::TRIGRAM_THRESHOLD))
      .order(Arel.sql("#{sql(TITLE_SIMILARITY_SQL)} DESC"), :id)
      .limit(Memory::RESULT_DEPTH).pluck(:id)
  end

  # The query's words as the dictionary indexes them: accents removed, stemmed, no stop words.
  def query_terms
    @query_terms ||= Memory.connection.select_values(sql(QUERY_TERMS_SQL))
  end

  def prefix_term(term)
    "'#{term.gsub("'", "''")}':*"
  end

  # Pages holding any of the query's words, those holding its rarest words first, so a question
  # ("how often are secrets rotated?") still finds the page no page holds every word of. Each
  # word weighs its inverse document frequency in the account, as BM25 does; GBrain's keyword
  # arm falls back the same way (src/core/search/keyword-or-rarity.ts).
  def rare_term_candidate_ids
    terms = rarest_query_terms
    return [] if terms.empty?

    matches = terms_matched_by_page(terms.map { |term| prefix_term(term) })
    weights = term_weights(matches.values.transpose.map(&:sum))
    @term_weights = terms.map { |term| prefix_term(term) }.zip(weights).to_h if matches.any?
    matches.sort_by { |_, matched| -matched.zip(weights).sum { |hit, weight| hit * weight } }
      .first(Memory::RESULT_DEPTH).map(&:first)
  end

  # The query's words that some page holds, rarest first, at most RARE_TERM_LIMIT of them: a long
  # question keeps the words that tell pages apart, wherever they sit in it.
  def rarest_query_terms
    return query_terms if query_terms.size <= Memory::RARE_TERM_LIMIT

    counts = @memories.pick(*query_terms.map do |term|
      Arel.sql(sql("count(*) FILTER (WHERE #{TERMS_MATCH_SQL})", terms: prefix_term(term)))
    end
                           )
    query_terms.zip(counts).select { |_, count| count.positive? }
      .min_by(Memory::RARE_TERM_LIMIT) { |_, count| count }.map(&:first)
  end

  # { page id => [1 or 0 for each term] } for the pages holding at least one of the terms.
  def terms_matched_by_page(terms)
    @memories.where(sql(TERMS_MATCH_SQL, terms: terms.join(" | ")))
      .pluck(:id, Arel.sql(sql(TERM_FLAGS_SQL, terms:)))
      .to_h
  end

  # BM25's inverse document frequency of each term among the pages searched.
  def term_weights(page_counts)
    pages = @memories.count
    page_counts.map { |count| Math.log(1 + (pages - count + 0.5) / (count + 0.5)) }
  end

  def sql(fragment, **binds)
    binds = { query:, dictionary: Memory::SEARCH_DICTIONARY, **binds }
    Memory.sanitize_sql_array([ fragment, binds ])
  end

  # Pages ordered by their closest chunk: a page votes once, at its best passage's rank.
  def semantic_candidate_ids
    @keyword_only = false
    @closest_passages = {}
    @query_vector = Memory.embedding_for(query, timeout: Memory::QUERY_EMBEDDING_TIMEOUT).vector
    account_id = @memories.where_values_hash.fetch("account_id")
    @closest_passages = closest_chunks(Memory::Chunk.where(account_id:))
      .select { |chunk| chunk.neighbor_distance <= Memory::SEMANTIC_MAX_DISTANCE }
      .first(Memory::RESULT_DEPTH).to_h { |chunk| [ chunk.memory_id, chunk.content ] }
    @closest_passages.keys
  rescue RubyLLM::Error, RubyLLM::ConfigurationError, Faraday::Error => error
    Rails.logger.warn("Memory search fell back to keywords: #{error.class}: #{error.message}")
    @keyword_only = true
    []
  end

  # Each page's chunk nearest the query, nearest first. The nearest chunks are found before
  # joining pages, so Postgres can walk the chunks' HNSW index in a large account and scan
  # exactly in a small one; filtering pages first forces a full scan of the account.
  def closest_chunks(chunks)
    nearest = chunks.select(:memory_id, :content)
      .nearest_neighbors(:embedding, @query_vector, distance: "cosine")
      .limit(Memory::CHUNK_CANDIDATE_LIMIT)
    on_pages = Memory.with_iterative_index_scan do
      Memory::Chunk.unscoped.from(nearest, :memory_chunks).joins(:memory).merge(@memories)
        .select("memory_chunks.*").to_a
    end
    on_pages.sort_by(&:neighbor_distance).uniq(&:memory_id)
  end

  # The ranking with the pages that the best few results link to placed right after them, so a
  # question spanning two pages ("what does our contact at the customer renewing in May do on
  # weekends?") reaches the second page through the first, as GBrain's graph expansion does.
  def with_linked_pages(ranked_ids)
    sources = ranked_ids.first(Memory::LINK_EXPANSION_SOURCES)
    targets = Memory::Link.resolved.where(source_id: sources)
      .where(target_id: @memories.select(:id)).pluck(:source_id, :target_id)
      .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
    return ranked_ids if targets.empty?

    sources.flat_map { |id| [ id, *(targets.fetch(id, []) - sources) ] }.uniq | ranked_ids
  end

  # The best fused candidates in the reranker's order, or the fused order when it is off or fails.
  def reranked(fused_ids)
    @reranked = false
    candidates = fused_ids.first(Memory::RERANK_CANDIDATE_LIMIT)
    return fused_ids unless @rerank && Memory::Search::Reranker.enabled? && candidates.many?

    order = Memory::Search::Reranker.new(query, passages_for(candidates)).order
    return fused_ids unless order

    @reranked = true
    order + (fused_ids - candidates)
  end

  # Each candidate's title and its best passage, or its opening when it has no chunks.
  def passages_for(ids)
    pages = @memories.where(id: ids).select(:id, :title, :body).index_by(&:id)
    passages = @term_weights ? passages_with_rare_terms(ids) : closest_passages_for(ids)
    ids.to_h do |id|
      page = pages.fetch(id)
      [ id, [ page.title, passages.fetch(id) { page.content } ].join("\n\n") ]
    end
  end

  # Each page's chunk holding the most of the query's words, weighed by rarity, and the closest
  # to the query among equals. In a long page the chunk nearest in meaning can miss the one word
  # that answers (a name, a code), and the reranker judges only the passage it is shown; GBrain
  # keeps a keyword index per chunk for the same reason.
  def passages_with_rare_terms(ids)
    order = [
      "memory_chunks.memory_id",
      sql(CHUNK_TERM_WEIGHT_SQL, terms: @term_weights.keys, weights: @term_weights.values)
    ]
    if @query_vector
      order << sql("memory_chunks.embedding <=> CAST(:vector AS halfvec)",
        vector: "[#{@query_vector.join(",")}]"
      )
    end
    order << "memory_chunks.position"
    Memory::Chunk.where(memory_id: ids).joins(sql(CHUNK_WORDS_SQL))
      .select("DISTINCT ON (memory_chunks.memory_id) memory_chunks.memory_id, " \
        "memory_chunks.content"
             )
      .order(Arel.sql(order.join(", ")))
      .to_h { |chunk| [ chunk.memory_id, chunk.content ] }
  end

  # Each page's chunk closest to the query, or none when the query has no embedding.
  def closest_passages_for(ids)
    closest = @closest_passages.dup
    missing = ids - closest.keys
    if @query_vector && missing.any?
      closest_chunks(Memory::Chunk.where(memory_id: missing)).each do |chunk|
        closest[chunk.memory_id] = chunk.content
      end
    end
    closest
  end

  def passage_snippet(id)
    @closest_passages.to_h[id]&.squish&.truncate(Memory::SNIPPET_LENGTH, separator: " ")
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

  # Any of the query's words as a prefix, with tsquery syntax characters removed.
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
