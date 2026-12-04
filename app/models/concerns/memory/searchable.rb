module Memory::Searchable
  extend ActiveSupport::Concern

  # Starting values, to tune against real questions.
  QUERY_LENGTH_LIMIT = 500
  CANDIDATE_LIMIT = 20
  # Query words weighed by rarity; a longer question keeps its first words.
  RARE_TERM_LIMIT = 12
  # Words whose page counts are compared to find those rarest: a 500-character query can hold
  # a couple of hundred, and each is a count over every page. The longest are kept.
  RARE_TERM_CANDIDATE_LIMIT = 32
  # Pages read line by line for a dated question's event (Memory::Search).
  DATED_PAGE_LIMIT = 100
  # Nearest chunks read per query; a long page can hold several of them.
  CHUNK_CANDIDATE_LIMIT = 100
  # Fused candidates the reranker reorders before the results are cut to RESULT_LIMIT.
  RERANK_CANDIDATE_LIMIT = 20
  RESULT_LIMIT = 10
  # How far a search ranks, so its later pages come from the same ranking as its first.
  RESULT_DEPTH = 100
  # Top results whose linked pages are placed right after them (never for list questions).
  LINK_EXPANSION_SOURCES = 1
  FUSION_CONSTANT = 60
  TRIGRAM_THRESHOLD = 0.3
  # A query word no page holds may be a misspelled name: vocabulary words (Memory::NameWord)
  # within this many edits, one for words under NAME_TYPO_LENGTH letters, count as that name.
  NAME_EDIT_DISTANCE = 2
  NAME_TYPO_LENGTH = 5
  NAME_WORD_MINIMUM = 4
  # Cosine distance past which a page is unrelated to the query (similarity below 0.25).
  SEMANTIC_MAX_DISTANCE = 0.75
  # Searches run in web requests and the 20-second write budget, not the provider's 300s default.
  QUERY_EMBEDDING_TIMEOUT = 5
  # Assistants repeat searches; a query's vector never changes for one embedding model.
  QUERY_EMBEDDING_CACHE_FOR = 1.week
  SNIPPET_LENGTH = 300
  SEARCH_DICTIONARY = "english"
  # Private-use characters around highlighted words, so a page's own Markdown (`**bold**`)
  # is never mistaken for a highlight. They are stripped from page text before highlighting.
  HIGHLIGHT_START = "\u{E000}"
  HIGHLIGHT_STOP = "\u{E001}"
  HIGHLIGHT_OPTIONS = "StartSel=#{HIGHLIGHT_START}, StopSel=#{HIGHLIGHT_STOP}, " \
    "MaxFragments=1, MaxWords=35, MinWords=15"
  INDEX_LIMIT = 300
  INDEX_SEPARATOR = " · "
  TITLE_MATCH = "lower(title) IN (SELECT lower(name) FROM unnest(ARRAY[:names]::text[]) AS name)"
  ALIAS_MATCH = <<~SQL.squish
    EXISTS (SELECT 1 FROM unnest(aliases) AS alias, unnest(ARRAY[:names]::text[]) AS name
      WHERE lower(alias) = lower(name))
  SQL
  # Weighted words of a page, stored in search_document so keyword search reads an index.
  SEARCH_DOCUMENT_SQL = <<~SQL.squish
    SELECT setweight(to_tsvector(:dictionary, unaccent(:title)), 'A') ||
      setweight(to_tsvector(:dictionary, unaccent(:aliases)), 'B') ||
      setweight(to_tsvector(:dictionary, unaccent(:body)), 'C') ||
      setweight(to_tsvector(:dictionary, :dates), 'C')
  SQL

  included do
    before_save :index_words, if: -> {
      will_save_change_to_title? || will_save_change_to_aliases? || will_save_change_to_body?
    }
    after_save -> { Memory::NameWord.remember(account, [ title, *aliases ]) },
      if: -> { saved_change_to_title? || saved_change_to_aliases? }

    scope :indexed, ->(limit = INDEX_LIMIT) { active.recently_updated.limit(limit) }
    # Pages holding the phrase, its words stemmed and in order, through the keyword index.
    scope :mentioning, ->(phrase) do
      where("search_document @@ phraseto_tsquery(?, unaccent(?))", SEARCH_DICTIONARY, phrase)
    end
    # Pages whose slug, title or an alias is one of the names, in one query.
    scope :exact_match, ->(*names) do
      names = names.flatten
      where(slug: names.map(&:parameterize))
        .or(where(TITLE_MATCH, names:))
        .or(where(ALIAS_MATCH, names:))
    end
  end

  class_methods do
    # Hybrid keyword and semantic search over the active pages in scope (an account's memories).
    # rerank: false skips the reranker's model call and linked pages, for callers that judge the
    # matching candidates themselves.
    def search(query, rerank: true)
      Memory::Search.new(active, query, rerank:)
    end

    # The query's embedding, from the cache when the same accounts searched the same text
    # recently. Keyed by the accounts searched, so a fast answer never shows that another
    # account searched or saved the text.
    def query_vector(query, account_ids:)
      key = [
        "memory-query-vector",
        RubyLLM.config.default_embedding_model,
        Memory::EMBEDDING_DIMENSIONS,
        Digest::SHA256.hexdigest([ Array(account_ids).sort.join(","), query ].join("\n"))
      ]
      Rails.cache.fetch(key, expires_in: QUERY_EMBEDDING_CACHE_FOR) do
        embedding_for(query, timeout: QUERY_EMBEDDING_TIMEOUT).vector
      end
    end

    # The account's map for assistants: one `slug · kind · title · summary` line per active page.
    def index_for(account, limit: INDEX_LIMIT)
      index_page(account, limit:).first
    end

    # One page of the index, newest first, after an [updated_at, id] position: its lines, and the
    # position of its last line when more pages follow. Positions stay put as pages change, so a
    # page updated meanwhile moves to the top instead of shifting every later line.
    # kind and mentioning narrow it to the pages of one kind or holding a phrase, so an assistant
    # can list every page a question asks about ("which customers are in Berlin?").
    def index_page(account, limit:, after: nil, kind: nil, mentioning: nil)
      pages = account.memories.indexed(limit + 1)
      pages = pages.where(kind:) if kind
      pages = pages.mentioning(mentioning) if mentioning
      pages = pages.where("(memories.updated_at, memories.id) < (?, ?)", *after) if after
      rows = pages.pluck(:slug, :kind, :title, :summary, :updated_at, :id)
      shown = rows.first(limit)
      [
        shown.map { |row| row.first(4).join(INDEX_SEPARATOR) }.join("\n"),
        (shown.last.last(2) if rows.size > limit)
      ]
    end
  end

  # The page's opening, for results with no keyword to highlight.
  def search_snippet
    content.squish.truncate(SNIPPET_LENGTH, separator: " ")
  end

  private
  def index_words
    self.search_document = self.class.connection.select_value(self.class.sanitize_sql_array([
      SEARCH_DOCUMENT_SQL,
      {
        dictionary: SEARCH_DICTIONARY,
        title:,
        aliases: aliases.join(" "),
        body:,
        dates: Memory::DateWords.in_text(body)
      }
    ]
                                                                                           )
                                                             )
  end
end
