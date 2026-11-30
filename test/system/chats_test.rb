require "application_system_test_case"
require "ruby_llm/test_helper"

class ChatsTest < ApplicationSystemTestCase
  include RubyLLM::TestHelper

  setup do
    @queue_adapter = Chats::ReplyJob.queue_adapter
    Chats::ReplyJob.queue_adapter = :async
    stub_embedding_outage
  end

  teardown { Chats::ReplyJob.queue_adapter = @queue_adapter }

  test "ask about memory and watch the answer stream in with its tool call" do
    answer = "Acme builds engines, see [[acme]]. " + (1..40).map { |word| "word#{word}" }.join(" ")
    stub_replies tool_call(:memories_index, query: "Acme"), answer, interval: 0.05
    sign_in users(:ada)

    click_on "Chat"
    fill_in "Message", with: "What does Acme do?"
    click_on "Start chat"

    assert_text "What does Acme do?"
    assert_text "Searched memory for “Acme”"
    assert_selector "[data-streaming]", text: "word1"
    assert_text "word40", wait: 10
    assert_no_selector "[data-streaming]"
    assert_link "acme", href: account_memory_path(accounts(:ada_personal), memories(:acme))

    stub_replies "Still engines."
    fill_in "Message", with: "Anything else?"
    click_on "Send"
    assert_text "Still engines.", wait: 10
    assert_field "Message", with: ""
  end

  test "a failed reply says so" do
    stub_replies RubyLLM::BadRequestError.new("Bad request")
    sign_in users(:ada)

    click_on "Chat"
    fill_in "Message", with: "Hi"
    click_on "Start chat"

    assert_text "The reply failed", wait: 10
  end

  private
  def sign_in(user)
    visit new_magic_link_path
    fill_in "Email address", with: user.email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"
    visit magic_link_path(token: MagicLink.where(email_address: user.email_address).last.token)
    click_on "Sign in"
    assert_selector "h1", text: "Personal"
  end
end
