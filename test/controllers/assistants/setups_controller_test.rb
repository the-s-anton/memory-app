require "test_helper"

class Assistants::SetupsControllerTest < ActionDispatch::IntegrationTest
  test "anyone's assistant can read how to connect memory, as Markdown" do
    get setup_url

    assert_response :success
    assert_equal "text/markdown", response.media_type
    assert_includes response.body, mcp_url
    assert_includes response.body, "claude mcp add --transport http memory #{mcp_url}"
    assert_includes response.body, guide_url
  end

  test "it has the assistant seed a new memory by asking what it's for" do
    get setup_url

    assert_match(/## \d\. Start the memory/, response.body)
    assert_includes response.body, "What is this memory for?"
  end
end
