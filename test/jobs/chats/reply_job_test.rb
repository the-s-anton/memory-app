require "test_helper"
require "ruby_llm/test_helper"

class Chats::ReplyJobTest < ActiveJob::TestCase
  include RubyLLM::TestHelper

  setup do
    with_synthetic_api_key
    @chat = MemoryAgent.create!(membership: memberships(:ada_personal))
    @chat.ask_later("Give a short greeting")
  end

  test "a retried reply completes without duplicating the saved input" do
    stub_replies RubyLLM::ServiceUnavailableError.new("Unavailable"), "Hello"

    assert_enqueued_with(job: Chats::ReplyJob) { Chats::ReplyJob.perform_now(@chat.id) }
    assert_equal Chats::ReplyJob::RETRYING, @chat.reload.reply_error
    perform_enqueued_jobs

    assert_equal "Hello", @chat.reload.messages.order(:created_at).last.content
    assert_equal 1, @chat.messages.where(role: "user").count
    assert_nil @chat.reply_error
  end

  test "a reply that keeps failing asks the person to send again" do
    stub_replies(*Array.new(3) { RubyLLM::ServiceUnavailableError.new("Unavailable") })

    Chats::ReplyJob.perform_now(@chat.id)
    perform_enqueued_jobs
    assert_raises(RubyLLM::ServiceUnavailableError) { perform_enqueued_jobs }

    assert_equal "The reply failed. Send your message again.", @chat.reload.reply_error
  end

  test "a bad request is discarded and leaves the reply error on the chat" do
    stub_replies RubyLLM::BadRequestError.new("Bad request")

    assert_no_enqueued_jobs { Chats::ReplyJob.perform_now(@chat.id) }

    assert_equal "The reply failed. Send your message again.", @chat.reload.reply_error
  end

  test "the reply runs with the memory agent's tools" do
    stub_embedding_outage
    stub_replies tool_call(:memories_index), "Your memory has one page."

    Chats::ReplyJob.perform_now(@chat.id)

    assert_includes @chat.messages.find_by!(role: "tool").content, "acme · company · Acme"
  end
end
