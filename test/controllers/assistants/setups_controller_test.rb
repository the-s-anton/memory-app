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

  test "after the first pages it has the assistant suggest and save a few skills" do
    get setup_url

    assert_match(/## \d\. Add skills/, response.body)
    assert_includes response.body, "skills_save"
    Rails.configuration.x.skill_libraries.each_value do |url|
      assert_includes response.body, url
    end
    assert_includes response.body, skills_import_url
  end
end
