require "test_helper"

class Accounts::OverviewsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "the account opens on an overview of its pages, recent changes and maintenance" do
    jane = @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Jane Doe\nkind: person\n---\nJane is CTO.\n"
    )
    @account.memory_changes.create!(origin: :mcp, memory: jane, kind: :create, status: :applied,
      markdown: jane.body, decision_reason: "New person from the conversation",
      source_url: "https://example.com/jane"
    )
    @account.memory_changes.create!(origin: :mcp, status: :rejected, markdown: "Jane's password",
      decision_reason: "secret: Looks like a credential"
    )
    duplicate = @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Acme Inc\nkind: company\n---\nAcme again.\n"
    )
    duplicate.merge_into(memories(:acme), origin: :maintenance)
    @account.update!(memories_maintained_at: 2.hours.ago)

    get account_root_path(@account)

    assert_response :success
    assert_select "h1", "Personal"
    assert_select "#stat-pages", /2/
    assert_select "#stat-merges", /1/
    assert_select "#stat-sources", /1/
    assert_select "#stat-maintenance", /about 2 hours ago/
    assert_select "#recent-changes > li", count: 3
    assert_select "#recent-changes > li:first-child", /Merged into \[\[acme\]\]/
    assert_select "#recent-changes", /New person from the conversation/
    assert_select "#recent-changes", /secret: Looks like a credential/
    assert_select "#activity-chart rect", count: Memory::Change::ACTIVITY_DAYS
    assert_select "#connect-assistant code", mcp_url
    assert_select "turbo-cable-stream-source[signed-stream-name=?]",
      Turbo::StreamsChannel.signed_stream_name([ @account, :memory ])
  end

  test "an account without memories shows only onboarding, tailored to it" do
    accounts(:analytical_engine).update!(onboarded_at: nil)

    get account_root_path(accounts(:analytical_engine))

    assert_response :success
    assert_select "#onboarding"
    assert_select "#stat-pages", count: 0
    assert_select "#assistant-prompt", text: /Analytical Engine.*team account/m
    assert_select "#onboarding", /Waiting for the first memory/
  end

  test "a personal account's prompt says the memory is just for the person" do
    sign_in_as users(:grace)
    accounts(:grace_personal).update!(onboarded_at: nil)

    get account_root_path(accounts(:grace_personal))

    assert_select "#assistant-prompt", text: /personal account/
  end

  test "the dashboard reads its counts from the account instead of counting pages and sources" do
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      get account_root_path(@account)
    end

    assert_empty queries.grep(/COUNT\(.*FROM "memories"|COUNT\(DISTINCT/)
    assert_select "#stat-pages", /#{@account.memories.active.count}/
  end
end
