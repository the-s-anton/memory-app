# One hybrid search: keyword candidates and pages ranked by their closest chunk, fused by
# reciprocal rank, then reordered by the reranker when one is configured. Exact title, alias
# and slug matches always come first.
class Memory::Search
  Result = Data.define(:memory, :match, :snippet, :neighbours)
  Neighbour = Data.define(:relation, :memory, :direction)
  QUERY_TERMS_SQL = <<~SQL.squish
    SELECT unnest(tsvector_to_array(to_tsvector(:dictionary, unaccent(:query))))
  SQL
  # Several tsquery strings as rows, in order, for one query to test each.
  TERM_ROWS_SQL = "unnest(ARRAY[:terms]::text[]) WITH ORDINALITY AS term(query, position)"
  TERM_ROW_MATCH_SQL = "memories.search_document @@ to_tsquery(:dictionary, term.query)"
  # QUERY_TERMS_SQL for several texts in one query: a row per text and term.
  TEXTS_TERMS_SQL = <<~SQL.squish
    SELECT text.content, unnest(tsvector_to_array(to_tsvector(:dictionary, unaccent(text.content))))
    FROM unnest(ARRAY[:texts]::text[]) AS text(content)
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
  # Each line's weight: the summed weights of the query words it holds.
  LINE_TERM_WEIGHTS_SQL = <<~SQL.squish
    SELECT (SELECT coalesce(sum(term.weight), 0)
      FROM unnest(ARRAY[:terms]::text[], ARRAY[:weights]::float[]) AS term(query, weight)
      WHERE to_tsvector(:dictionary, unaccent(line.content)) @@ to_tsquery(:dictionary, term.query))
    FROM unnest(ARRAY[:lines]::text[]) WITH ORDINALITY AS line(content, position)
    ORDER BY line.position
  SQL
  HIGHLIGHT_SQL = <<~SQL.squish
    SELECT page.id, ts_headline(:dictionary, page.content, to_tsquery(:dictionary, :query), :options)
    FROM unnest(ARRAY[:ids]::uuid[], ARRAY[:contents]::text[]) AS page(id, content)
  SQL

  LIST_QUESTION = /\b(?:which|what) of\b|\b(?:list|every|all)\b|\bwhich (?:\w+s|people)\b/i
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
    name_ids = misspelled_name_candidate_ids
    dated_ids = dated_line_candidate_ids
    semantic_ids = semantic_candidate_ids
    exact_ids = @memories.exact_match(query).pluck(:id)
    lists = [ keyword_ids, term_ids, name_ids, dated_ids, semantic_ids ]
    head = fused(lists.map { |ids| ids.first(Memory::CANDIDATE_LIMIT) })
    @keyword_ids = keyword_ids | term_ids | name_ids | dated_ids
    ranked_ids = exact_ids + reranked(head - exact_ids)
    ranked_ids = with_linked_pages(ranked_ids) if @rerank && !list_question?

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

  # Pages whose title or aliases name what the query's unknown words misspell ("Aaorn Catsillo"
  # finds Aaron Castillo), those matching the most query words in their names first. A
  # misspelling inside a question defeats both the keyword index and title trigrams.
  def misspelled_name_candidate_ids
    words = name_like_words.select { it.length >= Memory::NAME_WORD_MINIMUM }.uniq
    unknown = unknown_words(words)
    known = words - unknown
    corrections = Memory::NameWord.corrections(account_ids, unknown)
    return [] if corrections.empty?

    @name_terms = terms_of(corrections.values.flatten | known)
    corrected = corrections.values.map { |names| name_query(names) }
    groups = corrected + known.map { name_query([ it ]) }.compact
    matches = @memories.where(sql(TERMS_MATCH_SQL, terms: corrected.join(" | ")))
      .pluck(:id, Arel.sql(sql(TERM_FLAGS_SQL, terms: groups)))
    ranked = matches.sort_by { |_, flags| -flags.sum }.first(Memory::CANDIDATE_LIMIT).map(&:first)
    @corrected_query = corrected_query(corrections, ranked.first)
    ranked
  end

  # The query's words that could be names, lowercased: in a query written with capitals, only
  # its capitalized words, so "whose" is never read as a misspelled "Ghosh"; in one typed all
  # lowercase, every word.
  def name_like_words
    words = query_words.scan(/[[:alpha:]]+/)
    words = words.grep(/\A[[:upper:]]/) if query_words.match?(/[[:upper:]]/)
    words.map(&:downcase)
  end

  # The query with its misspellings replaced by the best match's names, so the reranker judges
  # "Javier Quinn" rather than "Jaiver Qiunn".
  def corrected_query(corrections, best_id)
    names = @memories.where(id: best_id).pick(:title, :aliases).then do |title, aliases|
      [ title, *aliases ]
    end
    words = names.join(" ").unicode_normalize(:nfkd).delete("\u0300-\u036f").downcase
      .scan(/[[:alnum:]]+/)
    corrections.reduce(query) do |text, (typo, fixes)|
      fix = (fixes & words).first
      fix ? text.gsub(/(?<![[:alnum:]])#{Regexp.escape(typo)}(?![[:alnum:]])/i, fix) : text
    end
  end

  # The words no page holds, leaving out stop words the index drops. One query checks them all.
  def unknown_words(words)
    queries = terms_of(words).filter_map do |word, terms|
      [ word, terms.map { prefix_term(it) }.join(" & ") ] if terms.any?
    end
    return [] if queries.empty?

    held = @memories.where(sql(TERM_ROW_MATCH_SQL)).select(1).limit(1)
    found = Memory.unscoped.from(Arel.sql(sql(TERM_ROWS_SQL, terms: queries.map(&:last))))
      .order(Arel.sql("term.position")).pluck(held.arel.exists)
    queries.map(&:first).zip(found).reject(&:last).map(&:first)
  end

  # Each text's terms as the index writes them, in one query.
  def terms_of(texts)
    return {} if texts.empty?

    found = Memory.connection.select_rows(sql(TEXTS_TERMS_SQL, texts:)).group_by(&:first)
    texts.index_with { |text| found.fetch(text, []).map(&:last) }
  end

  # Pages with a line that holds a date the query names and its other rare words, best line
  # first, so "which project passed its security review in May 2026?" finds the page whose
  # timeline says so on one line, not a page with some May 2026 line and a security review
  # elsewhere.
  def dated_line_candidate_ids
    @dated_lines = {}
    words = (@term_weights || {}).except(*query_dates.map { prefix_term(it) })
    return [] if query_dates.empty? || words.empty?

    dates = query_dates.map { "'#{it}'" }.join(" | ")
    pages = @memories.where(sql(TERMS_MATCH_SQL, terms: "(#{dates}) & (#{words.keys.join(" | ")})"))
      .order(Arel.sql(sql(TERMS_RANK_SQL, terms: words.keys.join(" | "))), :id)
      .limit(Memory::DATED_PAGE_LIMIT).pluck(:id, :body)
    lines = pages.flat_map do |id, body|
      body.each_line.select { |line| line.match?(/\d/) && dated?(line) }
        .map { [ id, it ] }
    end
    return [] if lines.empty?

    weights = Memory.connection.select_values(sql(LINE_TERM_WEIGHTS_SQL, lines: lines.map(&:last),
      terms: words.keys, weights: words.values
    )
                                             )
    best = lines.zip(weights).select { |_, weight| weight.positive? }
      .group_by { |(id, _), _| id }.transform_values { it.max_by(&:last) }
      .sort_by { |_, (_, weight)| -weight }
    @dated_lines = best.to_h { |id, ((_, line), _)| [ id, line.strip ] }
    best.map(&:first)
  end

  def dated?(line)
    (Memory::DateWords.in_text(line).split & query_dates).any?
  end

  # A tsquery matching any of the names in a page's title or aliases (weights A and B).
  def name_query(names)
    lexemes = names.flat_map { @name_terms.fetch(it) }
    lexemes.uniq.map { "'#{it.gsub("'", "''")}':AB" }.join(" | ").presence&.then { "(#{it})" }
  end

  def account_ids
    @memories.where_values_hash.fetch("account_id")
  end

  # The query's words as the dictionary indexes them: accents removed, stemmed, no stop words,
  # with its dates as the index writes them (Memory::DateWords).
  def query_terms
    @query_terms ||= Memory.connection.select_values(sql(QUERY_TERMS_SQL, query: query_words)) +
      query_dates
  end

  def query_words
    query_with_dates.first
  end

  def query_dates
    query_with_dates.last
  end

  def query_with_dates
    @query_with_dates ||= Memory::DateWords.in_query(query)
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

    terms = query_terms.uniq.max_by(Memory::RARE_TERM_CANDIDATE_LIMIT, &:length)
    counts = @memories.pick(*terms.map do |term|
      Arel.sql(sql("count(*) FILTER (WHERE #{TERMS_MATCH_SQL})", terms: prefix_term(term)))
    end
                           )
    terms.zip(counts).select { |_, count| count.positive? }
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
    @query_vector = Memory.query_vector(query,
      account_ids: @memories.where_values_hash.fetch("account_id")
    )
    @closest_passages = closest_chunks(Memory::Chunk.where(account_id: account_ids))
      .select { |chunk| chunk.neighbor_distance <= Memory::SEMANTIC_MAX_DISTANCE }
      .first(Memory::RESULT_DEPTH).to_h { |chunk| [ chunk.memory_id, chunk.content ] }
    @closest_passages.keys
  rescue RubyLLM::Error, RubyLLM::ConfigurationError, Faraday::Error => error
    Rails.logger.warn("Search fell back to keywords: #{error.class}: #{error.message}")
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
  # True when the query asks for every page of a kind ("which of our customers are in Berlin?",
  # "list all projects"): its answers are many pages that match, so pages linked from the best
  # one would only take their slots.
  def list_question?
    query.match?(LIST_QUESTION)
  end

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

    question = Memory::DateWords.with_iso(@corrected_query || query)
    order = Memory::Search::Reranker.new(question, passages_for(candidates)).order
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
      [
        id,
        [ page.title, @dated_lines[id], passages.fetch(id) { page.content } ].compact
          .join("\n\n")
      ]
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
