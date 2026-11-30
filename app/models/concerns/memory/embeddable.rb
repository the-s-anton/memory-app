module Memory::Embeddable
  extend ActiveSupport::Concern

  EMBEDDING_DIMENSIONS = 1536
  # Stays under the embedding model's input window; the page itself is never cut.
  EMBEDDING_INPUT_LIMIT = 24_000

  included do
    has_neighbors :embedding, dimensions: EMBEDDING_DIMENSIONS

    after_commit :embed_later, on: %i[ create update ], if: :saved_change_to_body?
  end

  def embed
    embedding = RubyLLM.embed(embedding_input, dimensions: EMBEDDING_DIMENSIONS)
    update_columns(embedding: embedding.vector, embedding_model: embedding.model)
  end

  private
  def embed_later
    Memories::EmbedJob.perform_later(self)
  end

  def embedding_input
    [ title, aliases.join(", "), content ].compact_blank.join("\n\n").first(EMBEDDING_INPUT_LIMIT)
  end
end
