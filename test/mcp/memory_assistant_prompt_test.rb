require "test_helper"

class MemoryAssistantPromptTest < ActiveSupport::TestCase
  test "the per-message rule names only tools the server lists" do
    named = MemoryAssistantPrompt.turn_rule.scan(/`(\w+)`/).flatten

    assert_includes named, "search"
    assert_includes named, "memories_save"
    assert_empty named - McpEndpoint::TOOLS.map(&:name_value)
  end

  test "the per-message rule can be printed by a single-quoted shell command" do
    assert_not_includes MemoryAssistantPrompt.turn_rule, "'"
    assert_not_includes MemoryAssistantPrompt.turn_rule, "\n"
  end
end
