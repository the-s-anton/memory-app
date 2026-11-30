require "test_helper"

class Chats::ReplyJobTest < ActiveJob::TestCase
  test "a worker completes saved input without duplicating it on retry" do
    previous_key = RubyLLM.config.openai_api_key
    RubyLLM.config.openai_api_key = "synthetic-test-key"
    chat = Chat.create!(model: "gpt-4.1-mini")
    chat.ask_later("Give a short greeting")
    stub_request(:post, "https://api.openai.com/v1/responses").to_return(
      status: 503, body: { error: { message: "Unavailable" } }.to_json
    ).then.to_return(
      headers: { "Content-Type" => "application/json" },
      body: {
        id: "resp_test",
        model: "gpt-4.1-mini",
        status: "completed",
        output: [
          {
            type: "message",
            id: "msg_test",
            role: "assistant",
            content: [ { type: "output_text", text: "Hello", annotations: [] } ]
          }
        ],
        usage: { input_tokens: 5, output_tokens: 1, total_tokens: 6 }
      }.to_json
    )
    assert_enqueued_with(job: Chats::ReplyJob) { Chats::ReplyJob.perform_now(chat.id) }
    perform_enqueued_jobs
    assert_equal "Hello", chat.reload.messages.last.content
    assert_equal 1, chat.messages.where(role: "user").count
    assert chat.ruby_llm_usages.exists?
  ensure
    RubyLLM.config.openai_api_key = previous_key
  end
end
