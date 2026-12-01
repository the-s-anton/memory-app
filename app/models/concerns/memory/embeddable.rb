module Memory::Embeddable
  extend ActiveSupport::Concern

  EMBEDDING_DIMENSIONS = 1536
  # Texts per embeddings request; each chunk is at most a few thousand tokens.
  EMBEDDING_BATCH_SIZE = 64
  # Page embeddings run in a job; a slow provider can take its time there.
  PAGE_EMBEDDING_TIMEOUT = 60
  # Candidates an HNSW scan keeps while searching; at least the most rows any search reads.
  INDEX_SCAN_BREADTH = 100

  included do
    has_neighbors :embedding, dimensions: EMBEDDING_DIMENSIONS

    has_many :chunks, -> { order(:position) }, class_name: "Memory::Chunk", inverse_of: :memory,
      dependent: :delete_all

    after_commit :embed_later, on: %i[ create update ], if: :saved_change_to_body?
  end

  class_methods do
    # Nearest-neighbour queries in the block may use HNSW indexes even when filtered to one
    # account: pgvector 0.8 keeps scanning until it finds enough matching rows. Results come
    # back roughly nearest first; callers sort by neighbor_distance.
    def with_iterative_index_scan(&)
      transaction do
        connection.execute("SET LOCAL hnsw.iterative_scan = relaxed_order")
        connection.execute("SET LOCAL hnsw.ef_search = #{INDEX_SCAN_BREADTH}")
        yield
      end
    end

    def embedding_for(text, timeout:)
      RubyLLM.context { |config| config.request_timeout = timeout }
        .embed(text, dimensions: EMBEDDING_DIMENSIONS)
    end
  end

  # Re-chunks the page and embeds only chunks whose text is new, in batched requests. The page
  # vector is the normalized mean of its chunks, for nightly maintenance's neighbour check.
  # Nothing is stored when the page changed meanwhile; that edit enqueued its own embedding.
  def embed
    body_embedded = body
    passages = Memory::Chunk.split(content).map { |text| [ text, chunk_input(text) ] }
    vectors = chunks.pluck(:digest, :embedding, :embedding_model)
      .to_h { |digest, *vector_and_model| [ digest, vector_and_model ] }
    vectors.merge!(embed_new(passages.map(&:last).reject { vectors.key?(digest_of(it)) }))

    with_lock do
      store_chunks(passages, vectors) if body == body_embedded
    end
  end

  private
  def embed_later
    Memories::EmbedJob.perform_later(self)
  end

  def chunk_input(text)
    [ [ title, *aliases ].join(", "), text ].join("\n\n")
  end

  def digest_of(input)
    Digest::SHA256.hexdigest(input)
  end

  def embed_new(inputs)
    inputs.each_slice(EMBEDDING_BATCH_SIZE).each_with_object({}) do |batch, vectors|
      embedding = self.class.embedding_for(batch, timeout: PAGE_EMBEDDING_TIMEOUT)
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
        memory_id: id,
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
    Memory::Chunk.insert_all!(rows) if rows.any?
    chunks.reset
    # Touching updated_at puts the page back in front of nightly maintenance's neighbour check.
    update_columns(embedding: mean_of(rows.pluck(:embedding)),
      embedding_model: rows.pick(:embedding_model), updated_at: now
    )
  end

  def mean_of(vectors)
    return if vectors.empty?

    sum = vectors.transpose.map(&:sum)
    length = Math.sqrt(sum.sum { it**2 })
    length.zero? ? sum : sum.map { it / length }
  end
end
