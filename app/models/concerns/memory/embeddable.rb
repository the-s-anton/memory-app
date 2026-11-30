module Memory::Embeddable
  extend ActiveSupport::Concern

  EMBEDDING_DIMENSIONS = 1536
  # Stays under the embedding model's input window; the page itself is never cut.
  EMBEDDING_INPUT_LIMIT = 24_000
  # Page embeddings run in a job; a slow provider can take its time there.
  PAGE_EMBEDDING_TIMEOUT = 60

  included do
    has_neighbors :embedding, dimensions: EMBEDDING_DIMENSIONS

    after_commit :embed_later, on: %i[ create update ], if: :saved_change_to_body?
  end

  class_methods do
    def embedding_for(text, timeout:)
      RubyLLM.context { |config| config.request_timeout = timeout }
        .embed(text, dimensions: EMBEDDING_DIMENSIONS)
    end
  end

  def embed
    embedding = self.class.embedding_for(embedding_input, timeout: PAGE_EMBEDDING_TIMEOUT)
    # Touching updated_at puts the page back in front of nightly maintenance's neighbour check.
    update_columns(embedding: embedding.vector, embedding_model: embedding.model,
      updated_at: Time.current
    )
  end

  private
  def embed_later
    Memories::EmbedJob.perform_later(self)
  end

  def embedding_input
    [ title, aliases.join(", "), content ].compact_blank.join("\n\n").first(EMBEDDING_INPUT_LIMIT)
  end
end
