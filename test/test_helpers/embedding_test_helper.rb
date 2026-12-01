# Synthetic embeddings at the network boundary: no provider is ever called.
module EmbeddingTestHelper
  EMBEDDINGS_URL = "https://api.openai.com/v1/embeddings"

  # A unit vector along the given axes, so cosine distance is predictable.
  def synthetic_vector(*axes)
    Array.new(Memory::EMBEDDING_DIMENSIONS, 0.0).tap do |vector|
      axes.each { |axis| vector[axis] = 1.0 }
    end
  end

  # Answers each embeddings request with the vector for each input text, from the hash or,
  # for texts it doesn't name, the block.
  def stub_embeddings(vectors_by_input = {}, &vector_for)
    with_synthetic_api_key
    stub_request(:post, EMBEDDINGS_URL).to_return do |request|
      inputs = Array(JSON.parse(request.body)["input"])
      data = inputs.map.with_index do |input, index|
        vector = vectors_by_input.fetch(input) do
          vector_for ? vector_for.call(input) : raise("No synthetic embedding for #{input.inspect}")
        end
        { object: "embedding", index:, embedding: vector }
      end
      {
        headers: { "Content-Type" => "application/json" },
        body: {
          object: "list",
          model: "text-embedding-3-small",
          data:,
          usage: { prompt_tokens: 1, total_tokens: 1 }
        }.to_json
      }
    end
  end

  # Stores the page as one chunk with this vector, as if it had been embedded.
  def embed_synthetically(memory, vector)
    memory.chunks.delete_all
    memory.chunks.create!(position: 0, content: memory.content, digest: "synthetic",
      embedding: vector, embedding_model: "text-embedding-3-small"
    )
    memory.update_columns(embedding: vector)
  end

  def stub_embedding_outage
    with_synthetic_api_key
    stub_request(:post, EMBEDDINGS_URL).to_return(status: 503,
      body: { error: { message: "Down" } }.to_json
    )
  end

  private
  def with_synthetic_api_key
    RubyLLM.config.openai_api_key = "synthetic-test-key"
  end
end

ActiveSupport.on_load(:active_support_test_case) do
  include EmbeddingTestHelper

  setup { @openai_api_key_before_test = RubyLLM.config.openai_api_key }
  teardown { RubyLLM.config.openai_api_key = @openai_api_key_before_test }
end
