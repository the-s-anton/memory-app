# A skill's words and passages for search: its name, description and body in a GIN-indexed
# tsvector for keyword matches, and ~150-word chunks with embeddings for matches by meaning,
# so a long skill is found by the one passage that fits the query.
module Skill::Searchable
  extend ActiveSupport::Concern

  SEARCHED_ATTRIBUTES = %w[ name description body ].freeze
  SEARCH_DOCUMENT_SQL = <<~SQL.squish
    SELECT setweight(to_tsvector(:dictionary, unaccent(:name)), 'A') ||
      setweight(to_tsvector(:dictionary, unaccent(:description)), 'B') ||
      setweight(to_tsvector(:dictionary, unaccent(:body)), 'C')
  SQL

  included do
    has_many :chunks, -> { order(:position) }, class_name: "Skill::Chunk", inverse_of: :skill,
      dependent: :delete_all

    before_save :index_words, if: -> { (changed & SEARCHED_ATTRIBUTES).any? }
    after_commit :embed_later, on: %i[ create update ],
      if: -> { (saved_changes.keys & SEARCHED_ATTRIBUTES).any? }
  end

  class_methods do
    # Skills in scope (one or more accounts') matching the query, best first. semantic: false
    # skips the query embedding, for a caller that already knows the provider is down.
    def search(query, semantic: true)
      Skill::Search.new(all, query, semantic:)
    end
  end

  # Re-chunks the skill and embeds only passages whose text is new, as pages do
  # (Memory::Embeddable). Nothing is stored when the skill changed meanwhile; that save
  # enqueued its own embedding.
  def embed
    embedded = searched_text
    passages = Memory::Chunk.split(body).map { |text| [ text, "#{name}: #{description}\n\n#{text}" ] }
    vectors = chunks.pluck(:digest, :embedding, :embedding_model)
      .to_h { |digest, *vector_and_model| [ digest, vector_and_model ] }
    vectors.merge!(embed_new(passages.map(&:last).reject { vectors.key?(digest_of(it)) }))

    with_lock do
      store_chunks(passages, vectors) if searched_text == embedded
    end
  end

  private
  def searched_text
    attributes.values_at(*SEARCHED_ATTRIBUTES)
  end

  def index_words
    words = { dictionary: Memory::SEARCH_DICTIONARY, name: name.tr("-", " "), description:, body: }
    self.search_document = self.class.connection.select_value(
      self.class.sanitize_sql_array([ SEARCH_DOCUMENT_SQL, words ])
    )
  end

  def embed_later
    Skills::EmbedJob.perform_later(self)
  end

  def digest_of(input)
    Digest::SHA256.hexdigest(input)
  end

  def embed_new(inputs)
    inputs.each_slice(Memory::EMBEDDING_BATCH_SIZE).each_with_object({}) do |batch, vectors|
      embedding = Memory.embedding_for(batch, timeout: Memory::PAGE_EMBEDDING_TIMEOUT)
      batch.zip(embedding.vectors) do |input, vector|
        vectors[digest_of(input)] = [ vector, embedding.model ]
      end
    end
  end

  def store_chunks(passages, vectors)
    now = Time.current
    rows = passages.each_with_index.map do |(text, input), position|
      vector, model = vectors.fetch(digest_of(input))
      {
        skill_id: id,
        account_id:,
        position:,
        content: text,
        digest: digest_of(input),
        embedding: vector,
        embedding_model: model,
        created_at: now,
        updated_at: now
      }
    end
    chunks.delete_all
    Skill::Chunk.insert_all!(rows) if rows.any?
    chunks.reset
  end
end
