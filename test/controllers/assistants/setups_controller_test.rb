require "test_helper"

class Assistants::SetupsControllerTest < ActionDispatch::IntegrationTest
  test "anyone's assistant can read how to connect memory, as Markdown" do
    get setup_url

    assert_response :success
    assert_equal "text/markdown", response.media_type
    assert_includes response.body, mcp_url
    assert_includes response.body, "claude mcp add --transport http #{slug} #{mcp_url}",
      "older Claude Code without plugins"
    assert_includes response.body, guide_url
  end

  test "it has the assistant seed each empty account, going by what that account is for" do
    get setup_url

    assert_match(/## \d\. Start the memory/, response.body)
    assert_includes response.body, "What should I keep in"
    assert_includes response.body, "Settings, then Account"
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

  test "Claude Code installs our plugin, which carries the per-message memory rule" do
    get setup_url

    assert_includes response.body, "claude plugin marketplace add #{claude_code_marketplace_url}"
    assert_includes response.body, "claude plugin install #{slug}@#{slug}"
  end

  test "Codex gets the memory rule beside every message through a hook it trusts" do
    get setup_url

    hooks = JSON.parse(response.body[/```json\n(\{\s*"hooks".+?)```/m, 1])
    command = hooks.dig("hooks", "UserPromptSubmit").sole.fetch("hooks").sole.fetch("command")
    assert_equal MemoryAssistantPrompt.turn_rule, `#{command}`.strip
    assert_includes response.body, "~/.codex/hooks.json"
    assert_includes response.body, "/hooks"
  end

  test "chat apps get one line to paste and the exact settings page, from the one prompt" do
    get setup_url

    links = Rails.configuration.x.assistant_links
    assert_includes response.body, links.fetch(:claude_settings)
    assert_includes response.body, links.fetch(:chatgpt_personalization)
    assert_includes response.body, "I keep my memory in #{brand}."
  end

  private
  def brand = Rails.configuration.x.product_name
  def slug = brand.parameterize
end
