require "test_helper"

class Assistants::SkillsImportsControllerTest < ActionDispatch::IntegrationTest
  test "anyone's assistant can read how to copy the skills it has into an account" do
    get skills_import_url

    assert_response :success
    assert_equal "text/markdown", response.media_type
    assert_includes response.body, "skills_save"
    assert_includes response.body, "source_url"
    assert_includes response.body, "~/.claude/skills"
  end
end
