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
    assert_select "#connector code", mcp_url
    assert_select "turbo-cable-stream-source[signed-stream-name=?]",
      Turbo::StreamsChannel.signed_stream_name([ @account, :memory ])
  end

  test "a new account's overview says how memory gets written" do
    sign_in_as users(:grace)
    memories(:grace_note).destroy!

    get account_root_path(accounts(:grace_personal))

    assert_response :success
    assert_select "#stat-pages", /0/
    assert_select "#recent-changes", count: 0
    assert_select "p", /Nothing has changed yet/
  end
end
