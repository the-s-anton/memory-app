# Synthetic embeddings at the network boundary: no provider is ever called.
module EmbeddingTestHelper
  EMBEDDINGS_URL = "https://api.openai.com/v1/embeddings"

  # A unit vector along the given axes, so cosine distance is predictable.
  def synthetic_vector(*axes)
    Array.new(Memory::EMBEDDING_DIMENSIONS, 0.0).tap do |vector|
      axes.each { |axis| vector[axis] = 1.0 }
    end
  end

  # Answers each embeddings request with the vector for its input text.
  def stub_embeddings(vectors_by_input)
    with_synthetic_api_key
    stub_request(:post, EMBEDDINGS_URL).to_return do |request|
      input = Array(JSON.parse(request.body)["input"]).first
      vector = vectors_by_input.fetch(input) { raise "No synthetic embedding for #{input.inspect}" }
      {
        headers: { "Content-Type" => "application/json" },
        body: {
          object: "list",
          model: "text-embedding-3-small",
          data: [ { object: "embedding", index: 0, embedding: vector } ],
          usage: { prompt_tokens: 1, total_tokens: 1 }
        }.to_json
      }
    end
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
