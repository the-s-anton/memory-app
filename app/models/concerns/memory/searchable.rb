module Memory::Searchable
  extend ActiveSupport::Concern

  # Starting values, to tune against real questions.
  QUERY_LENGTH_LIMIT = 500
  CANDIDATE_LIMIT = 20
  # Query words weighed by rarity; a longer question keeps its first words.
  RARE_TERM_LIMIT = 12
  # Nearest chunks read per query; a long page can hold several of them.
  CHUNK_CANDIDATE_LIMIT = 100
  # Fused candidates the reranker reorders before the results are cut to RESULT_LIMIT.
  RERANK_CANDIDATE_LIMIT = 20
  RESULT_LIMIT = 10
  FUSION_CONSTANT = 60
  TRIGRAM_THRESHOLD = 0.3
  # Cosine distance past which a page is unrelated to the query (similarity below 0.25).
  SEMANTIC_MAX_DISTANCE = 0.75
  # Searches run in web requests and the 20-second write budget, not the provider's 300s default.
  QUERY_EMBEDDING_TIMEOUT = 5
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
  ALIAS_MATCH = "lower(:query) IN (SELECT lower(alias) FROM unnest(aliases) AS alias)"

  included do
    include PgSearch::Model

    pg_search_scope :keyword_search,
      against: { title: "A", aliases: "B", body: "C" },
      ignoring: :accents,
      using: {
        tsearch: { dictionary: SEARCH_DICTIONARY, prefix: true },
        trigram: { only: :title, threshold: TRIGRAM_THRESHOLD }
      }

    scope :indexed, -> { active.recently_updated.limit(INDEX_LIMIT) }
    scope :exact_match, ->(query) do
      where(slug: query.parameterize)
        .or(where("lower(title) = lower(:query)", query: query))
        .or(where(ALIAS_MATCH, query: query))
    end
  end

  class_methods do
    # Hybrid keyword and semantic search over the active pages in scope (an account's memories).
    # rerank: false skips the reranker's model call, for callers that judge candidates themselves.
    def search(query, rerank: true)
      Memory::Search.new(active, query, rerank:)
    end

    # The account's map for assistants: one `slug · kind · title · summary` line per active page.
    def index_for(account)
      account.memories.indexed.pluck(:slug, :kind, :title, :summary)
        .map { |fields| fields.join(INDEX_SEPARATOR) }
        .join("\n")
    end
  end

  # The page's opening, for results with no keyword to highlight.
  def search_snippet
    content.squish.truncate(SNIPPET_LENGTH, separator: " ")
  end
end
