require "test_helper"

class Memory::EmbeddableTest < ActiveJob::TestCase
  setup do
    @membership = memberships(:ada_personal)
  end

  test "creating or editing a page enqueues its embedding, other saves do not" do
    memory = nil
    assert_enqueued_with(job: Memories::EmbedJob) do
      memory = @membership.account.memories.create!(
        creator: @membership,
        body: "---\ntitle: Jane\nkind: person\n---\nCTO."
      )
    end

    assert_enqueued_with(job: Memories::EmbedJob, args: [ memory ]) do
      memory.update!(body: memory.body.sub("CTO.", "CEO."))
    end

    assert_no_enqueued_jobs(only: Memories::EmbedJob) { memory.touch }
  end

  test "embedding stores the provider's vector and model" do
    previous_key = RubyLLM.config.openai_api_key
    RubyLLM.config.openai_api_key = "synthetic-test-key"
    vector = Array.new(Memory::EMBEDDING_DIMENSIONS) { |index| index.odd? ? 0.5 : -0.5 }
    request = stub_request(:post, "https://api.openai.com/v1/embeddings")
      .with { |request| request.body.include?("Acme builds analytical engines.") }
      .to_return(
        headers: { "Content-Type" => "application/json" },
        body: {
          object: "list",
          model: "text-embedding-3-small",
          data: [ { object: "embedding", index: 0, embedding: vector } ],
          usage: { prompt_tokens: 8, total_tokens: 8 }
        }.to_json
      )

    Memories::EmbedJob.perform_now(memories(:acme))

    assert_requested request
    chunk = memories(:acme).chunks.sole
    assert_equal [ "Acme builds analytical engines.", vector, "text-embedding-3-small" ],
      [ chunk.content, chunk.embedding, chunk.embedding_model ]
    assert_in_delta 1.0, Math.sqrt(memories(:acme).reload.embedding.sum { it**2 }), 1e-3
    assert_equal "text-embedding-3-small", memories(:acme).embedding_model
  ensure
    RubyLLM.config.openai_api_key = previous_key
  end

  test "a long page is embedded as titled chunks in one request, its vector their mean" do
    memory = create_page(long_content)
    inputs = record_embedding_inputs { memory.embed }

    assert_equal 1, inputs.size
    assert_operator inputs.first.size, :>, 2
    assert inputs.first.all? { it.start_with?("Warehouse handbook\n\n") }
    assert_equal inputs.first.size, memory.chunks.count
    assert_equal memory.chunks.order(:position).pluck(:content),
      inputs.first.map { it.delete_prefix("Warehouse handbook\n\n") }
    page_vector = memory.reload.embedding
    assert_in_delta 1.0, Math.sqrt(page_vector.sum { it**2 }), 1e-3
    assert page_vector.each_with_index.select { |value, _| value.positive? }.size > 1,
      "the page vector mixes its chunks' directions"
  end

  test "editing one section re-embeds only the chunks that changed" do
    memory = create_page(long_content)
    record_embedding_inputs { memory.embed }
    unchanged = memory.chunks.order(:position).first

    memory.update!(body: memory.body.sub("Rule 12-3 says", "Rule twelve-3 says"))
    inputs = record_embedding_inputs { memory.reload.embed }.flatten

    assert_operator inputs.size, :<, memory.chunks.count
    assert inputs.any? && inputs.all? { it.include?("Rule twelve-3") }
    assert_equal unchanged.embedding, memory.chunks.first.embedding
    assert_includes memory.chunks.pluck(:content).join, "Rule twelve-3"
  end

  test "an embedding for text the page no longer has is not stored" do
    memory = create_page("Ships on Mondays.")
    stub_embeddings do |input|
      Memory.where(id: memory.id).update_all(body: memory.body.sub("Mondays", "Fridays"))
      synthetic_vector(input.length % 7)
    end

    memory.embed

    assert_empty memory.chunks
    assert_nil memory.reload.embedding
  end

  private
  def create_page(content)
    @membership.account.memories.create!(creator: @membership,
      body: "---\ntitle: Warehouse handbook\nkind: topic\n---\n#{content}\n"
    )
  end

  def long_content
    (1..12).map do |number|
      "## Section #{number}\n\n" + (1..6).map do |sentence|
        "Rule #{number}-#{sentence} says pallets for region #{number} leave dock #{sentence} " \
          "before the morning carriers arrive and after the night shift counts them."
      end.join(" ")
    end.join("\n\n")
  end

  # Each request's input texts, answering each text with a vector of its own.
  def record_embedding_inputs
    requests = []
    with_synthetic_api_key
    stub_request(:post, EmbeddingTestHelper::EMBEDDINGS_URL).to_return do |request|
      inputs = Array(JSON.parse(request.body)["input"])
      requests << inputs
      {
        headers: { "Content-Type" => "application/json" },
        body: {
          object: "list",
          model: "text-embedding-3-small",
          data: inputs.map.with_index do |input, index|
            { object: "embedding", index:, embedding: synthetic_vector(input.hash % 1536) }
          end,
          usage: { prompt_tokens: 1, total_tokens: 1 }
        }.to_json
      }
    end
    yield
    requests
  end
end
