require "test_helper"
require "ruby_llm/test_helper"

# The person-wide MCP server: one connector reaches every account its person belongs to.
class McpControllerTest < ActionDispatch::IntegrationTest
  include RubyLLM::TestHelper

  setup do
    @user = users(:ada)
    @personal = accounts(:ada_personal)
    @work = accounts(:analytical_engine)
    @work_membership = memberships(:ada_analytical_engine)
    @token = connector_token(@user)
    @work.memories.create!(creator: @work_membership,
      body: "---\ntitle: Acme deal\nkind: project\n---\nThe Acme deal closes in March.\n"
    )
    stub_embedding_outage
  end

  test "a request without a token is challenged with the person-wide resource metadata" do
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
      headers: { "Content-Type" => "application/json" }

    assert_response :unauthorized
    assert_includes response.headers["WWW-Authenticate"],
      %(resource_metadata="#{mcp_protected_resource_url}")
  end

  test "tokenless requests are limited per address, so one client can't block discovery" do
    121.times do
      post mcp_path, params: "{}",
        headers: { "Content-Type" => "application/json", "REMOTE_ADDR" => "203.0.113.9" }
    end
    assert_response :too_many_requests

    post mcp_path, params: "{}",
      headers: { "Content-Type" => "application/json", "REMOTE_ADDR" => "198.51.100.7" }

    assert_response :unauthorized
  end

  test "a JSON-RPC batch is refused, so one request is one call against the rate limit" do
    calls = Array.new(2) { |i| { jsonrpc: "2.0", id: i, method: "tools/list" } }
    post mcp_path, params: calls.to_json, headers: {
      "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json"
    }

    assert_response :bad_request
    assert_equal(-32600, response.parsed_body.dig("error", "code"))
  end

  test "a token bound to one account can't reach every account" do
    mcp_call(nil, connector_token(memberships(:ada_personal)), "tools/list")

    assert_response :unauthorized
    assert_includes response.headers["WWW-Authenticate"], %(error="invalid_token")
  end

  test "a person-wide token isn't accepted at one account's URL" do
    mcp_call(@personal, @token, "tools/list")

    assert_response :unauthorized
  end

  test "the first call marks the person connected, names the assistant and refreshes their pages" do
    assert_turbo_stream_broadcasts([ @personal, :memory ]) do
      assert_turbo_stream_broadcasts([ @work, :memory ]) do
        mcp_call(nil, @token, "tools/list")
        perform_enqueued_jobs
      end
    end
    assert @user.reload.assistant_connected?
    assert_equal "Claude", @user.assistant_name

    assert_no_changes -> { @user.reload.assistant_connected_at } do
      travel 1.minute { mcp_call(nil, @token, "tools/list") }
    end
  end

  test "initialize names every account the connection reaches" do
    body = mcp_call(nil, @token, "initialize",
      { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "t", version: "1" } }
    )

    assert_equal Rails.configuration.x.product_name, body.dig("result", "serverInfo", "title")
    instructions = body.dig("result", "instructions")
    assert_includes instructions, "- Personal (personal: only this person)\n"
    assert_includes instructions, "- Analytical Engine (shared with its members)\n"
    assert_includes instructions, "Pass `account` to memories_save"
  end

  test "initialize gives the brand mark and website, so connector lists show our logo" do
    body = mcp_call(nil, @token, "initialize",
      { protocolVersion: "2025-11-25", capabilities: {}, clientInfo: { name: "t", version: "1" } }
    )

    info = body.dig("result", "serverInfo")
    assert_equal root_url, info.fetch("websiteUrl")
    icons = info.fetch("icons")
    assert_equal %w[ image/png image/svg+xml ], icons.map { it.fetch("mimeType") }
    assert icons.all? { it.fetch("src").start_with?("http") }, "clients fetch icons by absolute URL"
  end

  test "memories_index without a query returns each account's index under its name" do
    result = call_tool(nil, @token, "memories_index")["result"]
    text = result.dig("content", 0, "text")

    assert_includes text, %(<memory_index account="Personal">\nacme · company · Acme)
    assert_includes text, %(<memory_index account="Analytical Engine">\nacme-deal · project)
    assert_no_match(/Compiler notes/, text)
    assert_equal [ "Personal", "Analytical Engine" ],
      result.dig("structuredContent", "accounts").pluck("name")
  end

  test "memories_index lists every page of a kind that mentions a phrase, for list questions" do
    personal = accounts(:ada_personal)
    membership = memberships(:ada_personal)
    [
      [ "Onyx Bio", "company", "A lab company based in Berlin." ],
      [ "Coral Freight", "company", "A freight company based in Berlin." ],
      [ "Slate", "company", "A company based in Pune." ],
      [ "Paolo Yamamoto", "person", "Works from Berlin." ]
    ].each do |title, kind, content|
      unit_of_work do
        personal.memories.create!(creator: membership,
          body: "---\ntitle: #{title}\nkind: #{kind}\n---\n#{content}\n"
        )
      end
    end

    result = call_tool(nil, @token, "memories_index",
      { account: "Personal", kind: "company", mentioning: "based in Berlin" }
    )["result"]
    index = result.dig("structuredContent", "accounts", 0, "index")

    assert_equal [ "coral-freight", "onyx-bio" ], index.lines.map { it.split(" · ").first }.sort
    refused = call_tool(nil, @token, "memories_index", { kind: "customer" })["result"]
    assert refused["isError"]
    assert_includes refused.dig("content", 0, "text"), "not one of"
  end

  test "search searches every account in one ranking and labels each result" do
    result = call_tool(nil, @token, "search", { query: "Acme" })["result"]
    results = result.dig("structuredContent", "results")

    assert_equal [ [ "acme", "Personal" ], [ "acme-deal", "Analytical Engine" ] ],
      results.map { |found| [ found["slug"], found["account"] ] }
    assert_equal account_memory_url(@work, "acme-deal"), results.last["url"]
    assert_includes result.dig("content", 0, "text"),
      "2. acme-deal · project · Acme deal · Analytical Engine"
  end

  test "past the person's daily search allowance, search skips the reranker's model call" do
    use_up_daily_allowance(:searches)
    @personal.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Boston office\nkind: project\n---\nWhere the Acme deal was signed.\n"
    )
    reranker = stub_request(:post, "https://api.openai.com/v1/responses").to_return(status: 500)
    previous = Rails.configuration.x.memory_rerank_model
    Rails.configuration.x.memory_rerank_model = "gpt-6-luna"

    result = call_tool(nil, @token, "search", { query: "deal" })["result"]

    assert_not result["isError"]
    assert_equal %w[ acme-deal boston-office ],
      result.dig("structuredContent", "results").pluck("slug").sort
    assert_not_requested reranker
  ensure
    Rails.configuration.x.memory_rerank_model = previous
  end

  test "past the person's daily save allowance, saves are refused before any model call" do
    use_up_daily_allowance(:saves)

    assert_no_difference -> { Memory::Change.count } do
      result = call_tool(nil, @token, "memories_save",
        { markdown: "Jane is CTO at Acme.", account: "Personal" }
      )["result"]

      assert result["isError"]
      assert_match(/daily limit/i, result.dig("content", 0, "text"))
    end
  end

  test "search searches only the named account" do
    result = call_tool(nil, @token, "search",
      { query: "Acme", account: "analytical engine" }
    )["result"]

    assert_equal [ "acme-deal" ], result.dig("structuredContent", "results").pluck("slug")
  end

  test "an account the person doesn't belong to is refused, naming the accounts they can use" do
    result = call_tool(nil, @token, "search",
      { query: "Compiler", account: accounts(:grace_personal).id }
    )["result"]

    assert result["isError"]
    text = result.dig("content", 0, "text")
    assert_includes text, "Personal, Analytical Engine"
    assert_no_match(/Only Grace/, text)
  end

  test "fetch finds a slug in whichever account holds it" do
    result = call_tool(nil, @token, "fetch", { id: "acme-deal" })["result"]

    assert_equal "Analytical Engine", result.dig("structuredContent", "metadata", "account")
    assert_includes result.dig("content", 0, "text"),
      "acme-deal · project · Acme deal · Analytical Engine"
  end

  test "fetch shows a long timeline's newest lines and pages back through the earlier ones" do
    lines = Array.new(60) { |n| "- **2026-01-01** | Event #{n} [Source: Ada, 2026-01-01]" }
    @work.memories.create!(creator: @work_membership,
      body: "---\ntitle: Orbit\nkind: project\n---\nOrbit ships.\n\n## Timeline\n" +
        lines.join("\n")
    )

    newest = call_tool(nil, @token, "fetch", { id: "orbit" })["result"]
    cursor = newest.dig("structuredContent", "next_timeline_cursor")
    earlier = call_tool(nil, @token, "fetch", { id: "orbit", timeline_cursor: cursor })["result"]

    assert_includes newest.dig("content", 0, "text"), "10 earlier timeline lines not shown"
    assert_includes newest.dig("structuredContent", "hint"), cursor
    assert_not_includes newest.dig("structuredContent", "text"), "Event 59 "
    assert_includes earlier.dig("structuredContent", "text"), "Event 59 "
    assert_not_includes earlier.dig("structuredContent", "text"), "Event 49 "
    assert_nil earlier.dig("structuredContent", "next_timeline_cursor")
  end

  test "fetch asks for the account when two accounts hold the slug" do
    @work.memories.create!(creator: @work_membership,
      body: "---\ntitle: Acme\nkind: company\n---\nAcme is our client.\n"
    )

    ambiguous = call_tool(nil, @token, "fetch", { id: "acme" })["result"]
    work = call_tool(nil, @token, "fetch", { id: "acme", account: @work.id })["result"]

    assert ambiguous["isError"]
    assert_includes ambiguous.dig("content", 0, "text"), "Personal, Analytical Engine"
    assert_includes work.dig("structuredContent", "text"), "our client"
  end

  test "fetch can't reach an account the person doesn't belong to" do
    result = call_tool(nil, @token, "fetch", { id: "compiler-notes" })["result"]

    assert result["isError"]
    assert_no_match(/Only Grace/, result.dig("content", 0, "text"))
  end

  test "memories_save needs an account when the person has several, and saves nothing" do
    assert_no_difference -> { Memory::Change.count } do
      result = call_tool(nil, @token, "memories_save",
        { markdown: "---\ntitle: Jane\nkind: person\n---\nJane is CTO at Acme.\n" }
      )["result"]

      assert result["isError"]
      assert_includes result.dig("content", 0, "text"),
        "Personal (personal: only this person); Analytical Engine"
    end
  end

  test "memories_save saves into the named account as the person's membership there" do
    markdown = "---\ntitle: Jane Doe\nkind: person\n---\nJane is CTO at Acme.\n"
    stub_replies({
      decision: "create",
      target_slug: nil,
      markdown: markdown,
      reason: "New person",
      confidence: 0.9
    }.to_json
                )

    result = call_tool(nil, @token, "memories_save",
      { markdown: markdown, account: "Analytical Engine" }
    )["result"]

    assert_equal "jane-doe", result.dig("structuredContent", "slug")
    change = Memory::Change.last
    assert_equal [ @work, @work_membership, "mcp" ],
      [ change.account, change.submitted_by, change.origin ]
  end

  test "memories_forget removes a fact, names other pages that still hold it, and logs no text" do
    page = @work.memories.find_by!(slug: "acme-deal")
    @work.memories.create!(creator: @work_membership,
      body: "---\ntitle: Acme renewal\nkind: project\n---\nThe renewal also closes in March.\n"
    )

    result = call_tool(nil, @token, "memories_forget",
      { slug: "acme-deal", fact: "closes in March", account: "Analytical Engine" }
    )["result"]

    assert_not_includes page.reload.body, "March"
    assert_equal [ "forgotten", [ "acme-renewal" ] ],
      result["structuredContent"].values_at("status", "still_mentioned_on")
    assert_not_includes @work.tool_invocations.last.arguments.to_json, "March"
  end

  test "memories_forget refuses text the page doesn't hold and forgets nothing" do
    result = call_tool(nil, @token, "memories_forget",
      { slug: "acme-deal", fact: "closes in May", account: "Analytical Engine" }
    )["result"]

    assert result["isError"]
    assert_includes @work.memories.find_by!(slug: "acme-deal").body, "closes in March"
  end

  test "a call across accounts is recorded only in the personal account, so teams never see it" do
    assert_difference -> { @personal.tool_invocations.count } => 1,
      -> { @work.tool_invocations.count } => 2 do
      call_tool(nil, @token, "search", { query: "Acme" })
      call_tool(nil, @token, "search", { query: "deal", account: "Analytical Engine" })
      call_tool(nil, @token, "memories_save",
        { markdown: "---\ntitle: K\n---\nsk-live-#{"a" * 32}", account: "Analytical Engine" }
      )
    end
  end

  test "searches, reads and saves are counted for analytics by assistant, member and account" do
    call_tool(nil, @token, "search", { query: "Acme" })
    call_tool(nil, @token, "search", { query: "zebra", account: "Analytical Engine" })
    call_tool(nil, @token, "fetch", { id: "acme-deal" })
    call_tool(nil, @token, "memories_save",
      { markdown: "---\ntitle: K\n---\nsk-live-#{"a" * 32}", account: "Analytical Engine" }
    )

    assert_equal [ [ "Claude", 1, 0, 0, 0 ] ], usage(@personal),
      "a search across accounts counts only in the personal account, like its call record"
    assert_equal [ [ "Claude", 1, 1, 1, 1 ] ], usage(@work)
    assert_equal 1, @work.memories.find_by!(slug: "acme-deal").reads_count
  end

  test "an account the person leaves drops out of the connection at once" do
    grace = users(:grace)
    membership = @work.memberships.create!(user: grace)
    token = connector_token(grace)
    assert_equal [ "acme-deal" ], call_tool(nil, token, "search",
      { query: "Acme" }
    ).dig("result", "structuredContent", "results").pluck("slug")

    membership.destroy!

    result = call_tool(nil, token, "search", { query: "Acme" })["result"]
    assert_empty result.dig("structuredContent", "results")
  end

  test "the index resource covers every account" do
    resource = mcp_call(nil, @token, "resources/read", { uri: "memory://index" })

    text = resource.dig("result", "contents", 0, "text")
    assert_includes text, %(<memory_index account="Personal">)
    assert_includes text, %(<memory_index account="Analytical Engine">)
  end

  private
  def usage(account)
    account.usage_days.pluck(:assistant, :searches, :missed_searches, :reads, :saves)
  end

  # Spread across the person's accounts: the allowance is the person's, not one account's.
  def use_up_daily_allowance(counter)
    limit = Account::UsageDay::DAILY_LIMITS.fetch(counter)
    Account::UsageDay.record(memberships(:ada_personal), assistant: "Claude", counter => limit - 1)
    Account::UsageDay.record(@work_membership, assistant: "ChatGPT", counter => 1)
  end
end
