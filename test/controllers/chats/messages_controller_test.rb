require "test_helper"

class Chats::MessagesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as users(:ada)
    @membership = memberships(:ada_personal)
    @account = @membership.account
    with_synthetic_api_key
    @chat = @membership.chats.create!(model: RubyLLM.config.default_model)
  end

  test "sending a message saves it and queues the reply" do
    assert_enqueued_with(job: Chats::ReplyJob, args: [ @chat.id ]) do
      post account_chat_messages_path(@account, @chat),
        params: { message: { content: "And Jane?" } }
    end

    assert_redirected_to account_chat_path(@account, @chat)
    assert_equal [ "And Jane?" ], @chat.messages.where(role: "user").pluck(:content)
  end

  test "a blank message queues nothing" do
    assert_no_enqueued_jobs do
      post account_chat_messages_path(@account, @chat), params: { message: { content: "" } }
    end

    assert_response :unprocessable_entity
    assert_empty @chat.messages
  end

  test "another person's chat can't be written to" do
    other = @account.memberships.create!(user: users(:grace)).chats.create!(
      model: RubyLLM.config.default_model
    )

    post account_chat_messages_path(@account, other), params: { message: { content: "Hi" } }

    assert_response :not_found
    assert_empty other.messages
  end
end
