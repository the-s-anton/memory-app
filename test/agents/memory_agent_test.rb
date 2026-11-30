require "test_helper"
require "ruby_llm/test_helper"

class MemoryAgentTest < ActiveSupport::TestCase
  include RubyLLM::TestHelper

  GRACE = <<~MARKDOWN
    ---
    title: Grace Hopper
    kind: person
    ---
    Grace wrote the first compiler.

    ## Facts
    - [role] Compiler pioneer [Source: Ada via chat, 2026-11-30]
  MARKDOWN

  setup do
    @membership = memberships(:ada_personal)
    stub_embedding_outage
  end

  test "searches the account's memory with a tool call and answers from the result" do
    stub_replies tool_call(:memories_index, query: "Acme"), "Acme builds engines [[acme]]."
    chat = MemoryAgent.create!(membership: @membership)

    chat.ask "What does Acme do?"

    result = chat.messages.find_by!(role: "tool")
    assert_includes result.content, %(<memory_snippet slug="acme">)
    assert_includes result.content, "analytical engines"
    assert_equal "Acme builds engines [[acme]].", chat.messages.order(:created_at).last.content
    assert_equal @membership.account, chat.account
  end

  test "the chat's tools reach only its own account" do
    stub_replies tool_call(:memories_get, slug: "compiler-notes"), "I can't find that page."
    chat = MemoryAgent.create!(membership: @membership)

    chat.ask "Open compiler-notes"

    assert_includes chat.messages.find_by!(role: "tool").content, "No page has the slug"
    assert_no_match "Only Grace", chat.messages.pluck(:content).join
  end

  test "remember this saves through the write checks and reports where it landed" do
    decision = {
      decision: "create",
      target_slug: "",
      markdown: GRACE,
      reason: "New person",
      confidence: 0.9
    }.to_json
    stub_replies tool_call(:memories_create, markdown: GRACE), decision,
      "Saved to [[grace-hopper]]."
    chat = MemoryAgent.create!(membership: @membership)

    chat.ask "Remember that Grace wrote the first compiler"

    change = @membership.account.memory_changes.sole
    assert change.applied?
    assert change.chat?
    assert_equal @membership, change.submitted_by
    assert_match "Applied: create grace-hopper", chat.messages.find_by!(role: "tool").content
  end
end
