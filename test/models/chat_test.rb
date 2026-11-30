require "test_helper"

class ChatTest < ActiveSupport::TestCase
  class LookupTool < RubyLLM::Tool
    description "Read a synthetic record"
    parameter :reference, type: :string

    def execute(reference:)
      { reference: reference, status: "ready" }
    end
  end

  test "tool requests and results survive reloading the conversation" do
    previous_key = RubyLLM.config.openai_api_key
    RubyLLM.config.openai_api_key = "synthetic-test-key"
    chat = Chat.create!(membership: memberships(:ada_personal), model: "gpt-4.1-mini")
    tool = LookupTool.new
    outputs = [
      [
        {
          type: "function_call",
          id: "fc_test",
          call_id: "call_test",
          name: tool.name,
          arguments: { reference: "demo" }.to_json
        }
      ],
      [
        {
          type: "message",
          id: "msg_test",
          role: "assistant",
          content: [ { type: "output_text", text: "Ready", annotations: [] } ]
        }
      ]
    ]
    stub_request(:post, "https://api.openai.com/v1/responses").to_return(*outputs.map do |output|
      {
        headers: { "Content-Type" => "application/json" },
        body: {
          id: "resp_test",
          model: "gpt-4.1-mini",
          status: "completed",
          output: output,
          usage: { input_tokens: 10, output_tokens: 5, total_tokens: 15 }
        }.to_json
      }
    end
                                                                        )
    chat.with_tools(tool).ask("Look up demo")
    saved = Chat.find(chat.id)
    request = saved.messages.find(&:tool_call?)
    assert_equal "demo", request.tool_calls.first.arguments.fetch("reference")
    assert_includes saved.messages.find_by!(role: "tool").content, "ready"
    assert_equal "Ready", saved.messages.last.content
    assert_equal 2, saved.ruby_llm_usages.count
  ensure
    RubyLLM.config.openai_api_key = previous_key
  end
end
