require "test_helper"

class Assistants::GuidesControllerTest < ActionDispatch::IntegrationTest
  test "the usage guide carries the same rules the MCP server sends" do
    get guide_url

    assert_response :success
    assert_equal "text/markdown", response.media_type
    assert_includes response.body, MemoryAssistantPrompt::TEXT
  end
end
