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
    assert_equal vector, memories(:acme).reload.embedding
    assert_equal "text-embedding-3-small", memories(:acme).embedding_model
  ensure
    RubyLLM.config.openai_api_key = previous_key
  end
end
