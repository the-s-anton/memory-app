require "test_helper"

# Skills over the person-wide MCP server: a short catalog in the instructions, the full
# SKILL.md on demand, and saves into an account every member shares.
class McpSkillsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:ada)
    @work = accounts(:analytical_engine)
    @work_membership = memberships(:ada_analytical_engine)
    @token = connector_token(@user)
    @work.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "1. Look up the team's review rules in memory.\n2. Read the diff."
    )
  end

  test "the instructions list each skill in one line and say to load it before the task" do
    instructions = initialize_session.dig("result", "instructions")

    assert_includes instructions, "- pr-review (Analytical Engine): Review a pull request"
    assert_includes instructions, "skills_get"
    assert_not_includes instructions, "Read the diff"
  end

  test "skills_get returns the skill as SKILL.md" do
    body = call_tool(nil, @token, "skills_get", { name: "pr-review" })
    result = body["result"]

    assert_not result["isError"]
    assert_includes result.dig("content", 0, "text"),
      "---\nname: pr-review\ndescription: Review a pull request\n---\n\n1. Look up"
    assert_equal "Analytical Engine", result.dig("structuredContent", "account")
    assert_includes result.dig("structuredContent", "hint"), "Follow these steps for this task"
  end

  test "skills_get marks the skill as an account's text, so it can't reach past the user's ask" do
    text = call_tool(nil, @token, "skills_get", { name: "pr-review" }).dig("result", "content", 0,
      "text"
    )

    assert_match(/\A<skill name="pr-review" account="Analytical Engine">\n---\n/, text)
    assert_includes text, "</skill>"
    assert_includes text, "other accounts"
  end

  test "a write-only connection's instructions leave out the skill catalog" do
    @token = connector_token(@user, scopes: "memory:write")

    instructions = initialize_session.dig("result", "instructions")

    assert_not_includes instructions, "pr-review"
  end

  test "past the person's daily save allowance, skills_save saves nothing" do
    Account::UsageDay.record(@work_membership, assistant: "Claude",
      saves: Account::UsageDay::DAILY_LIMITS.fetch(:saves)
    )

    result = call_tool(nil, @token, "skills_save", {
      name: "notes",
      account: "Analytical Engine",
      category: "writing",
      description: "Take notes",
      body: "Write them down."
    }
    )["result"]

    assert result["isError"]
    assert_not @work.skills.exists?(name: "notes")
  end

  test "a skill keeps only its newest versions" do
    skill = @work.skills.find_by!(name: "pr-review")

    (Skill::HISTORY_LIMIT + 2).times { |i| skill.update!(body: "Step #{i}.") }

    assert_equal Skill::HISTORY_LIMIT, skill.versions.count
  end

  test "skills_get with an unknown name lists the skills there are" do
    result = call_tool(nil, @token, "skills_get", { name: "sales-call" })["result"]

    assert result["isError"]
    assert_includes result.dig("content", 0, "text"), "pr-review (Analytical Engine)"
  end

  test "skills_save adds a team's variant to the account it names" do
    result = call_tool(nil, @token, "skills_save", {
      name: "pr-review",
      account: "Analytical Engine",
      category: "coding",
      description: "Review a pull request after checking Jira and Slack",
      body: "1. Open the Jira ticket.\n2. Read the Slack thread.\n3. Read the diff."
    }
    )["result"]

    assert_not result["isError"]
    skill = @work.skills.find_by!(name: "pr-review")
    assert_includes skill.body, "Open the Jira ticket"
    assert_equal @work_membership, skill.creator
    assert_includes result.dig("structuredContent", "hint"), "Tell the user it is saved"
  end

  test "skills_save imports a skill from a link with its source and licence" do
    url = "https://github.com/anthropics/skills/blob/main/skills/pdf/SKILL.md"
    result = call_tool(nil, @token, "skills_save", {
      name: "pdf",
      account: "Analytical Engine",
      category: "writing",
      description: "Work with PDFs",
      body: "1. Open the file.",
      source_url: url,
      license: "Apache-2.0"
    }
    )["result"]

    assert_not result["isError"]
    assert_equal [ url, "Apache-2.0" ],
      @work.skills.find_by!(name: "pdf").values_at(:source_url, :license)
  end

  test "skills_save needs an account when the connection reaches several" do
    result = call_tool(nil, @token, "skills_save", {
      name: "notes", category: "writing", description: "Take notes", body: "Write them down."
    }
    )["result"]

    assert result["isError"]
    assert_includes result.dig("content", 0, "text"), "Pass `account`"
  end

  test "a read-only connection can load skills but not save them" do
    token = connector_token(@user, scopes: "memory:read")

    tools = mcp_call(nil, token, "tools/list").dig("result", "tools").pluck("name")

    assert_includes tools, "skills_get"
    assert_not_includes tools, "skills_save"
  end

  test "skills_get returns a long skill in parts, each pointing at the next" do
    step = "1. Check the release notes for this step before you continue.\n"
    @work.skills.create!(name: "release", description: "Ship a release",
      category: "operations", body: step * 1_500
    )

    first = call_tool(nil, @token, "skills_get", { name: "release" })["result"]
    parts = [ first ]
    while (cursor = parts.last.dig("structuredContent", "next_cursor"))
      assert_includes parts.last.dig("structuredContent", "hint"), cursor
      parts << call_tool(nil, @token, "skills_get", { name: "release", cursor: })["result"]
    end

    assert_operator parts.size, :>, 1
    assert parts.none? { |part| part["isError"] }
    assert parts.first.dig("content", 0,
      "text"
    ).start_with?(%(<skill name="release" account="Analytical Engine">\n---\nname: release))
    assert_includes parts.last.dig("structuredContent", "hint"), "Follow these steps for this task"
    assert_equal @work.skills.find_by!(name: "release").skill_md,
      parts.sum("") { |part| part.dig("structuredContent", "skill_md") }
  end

  test "skills_save takes a body of any reasonable length" do
    body_schema = mcp_call(nil, @token, "tools/list").dig("result", "tools")
      .find { |tool| tool["name"] == "skills_save" }.dig("inputSchema", "properties", "body")

    assert_nil body_schema["maxLength"]
  end

  test "search lists matching skills apart from pages, to load with skills_get" do
    stub_embedding_outage

    result = call_tool(nil, @token, "search", { query: "review rules" })["result"]

    assert_not result["isError"]
    assert_equal [
      {
        "name" => "pr-review",
        "account" => "Analytical Engine",
        "description" => "Review a pull request"
      }
    ],
      result.dig("structuredContent", "skills").map { it.slice("name", "account", "description") }
    assert_includes result.dig("content", 0, "text"), "pr-review (Analytical Engine)"
    assert_includes result.dig("content", 0, "text"), "skills_get"
  end

  private
  def initialize_session
    mcp_call(nil, @token, "initialize",
      { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "t", version: "1" } }
    )
  end
end
