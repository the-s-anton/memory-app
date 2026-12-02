require "test_helper"

class Accounts::AnalyticsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:analytical_engine)
    @ada = memberships(:ada_analytical_engine)
    @grace = @account.memberships.create!(user: users(:grace))
  end

  test "analytics shows growth, use by assistant and member, most read pages and accuracy" do
    travel_to 3.days.ago do
      write("Acme deal", "## Facts\n- Closes in March ([source](https://example.com/deal))\n")
    end
    jane = write("Jane Doe", "## Facts\n- ~~CTO~~ [Source: Ada, 2026-01-01]\n- CEO [Source: Ada]\n")
    3.times { jane.record_read }
    Account::UsageDay.record(@ada, assistant: "Claude", searches: 3, missed_searches: 1, reads: 2)
    Account::UsageDay.record(@grace, assistant: "ChatGPT", searches: 1, saves: 1)
    @account.memory_changes.create!(origin: :mcp, status: :rejected, rejection_rule: "secret",
      markdown: "x"
    )

    get account_analytics_path(@account)

    assert_response :success
    assert_inertia_component "accounts/analytics"
    assert_inertia_props stats: { pages: 2, pages_added: 2, facts: 2, lookups: 6, hit_rate: 75 }
    growth = inertia.props[:growth]
    assert_equal 30, growth.size
    assert_equal [ 1, 2 ], [ growth[-4][:pages], growth.last[:pages] ],
      "days without a snapshot carry the last known size forward"
    assert_equal [ [ "Claude", 3, 2, 0 ], [ "ChatGPT", 1, 0, 1 ] ],
      inertia.props[:assistants].map { it.values_at(:name, :searches, :reads, :saves) }
    assert_equal [ "ada@example.com", "grace@example.com" ],
      inertia.props[:members].pluck(:name).sort
    assert_equal [ [ "Jane Doe", 3 ] ], inertia.props[:top_pages].map {
      it.values_at(:title, :reads)
    }
    accuracy = inertia.props[:accuracy]
    assert_equal [ 0, 1, 1, 1 ],
      accuracy.values_at(:saved, :rejected, :linked_facts, :superseded_facts)
    assert_equal [ [ "Looked like a password or key", 1 ] ],
      accuracy[:reasons].map { it.values_at(:label, :count) }
    assert_equal account_changes_path(@account, origin: "maintenance"),
      inertia.props[:upkeep][:changes_path], "upkeep links to its changes in Activity"
  end

  test "analytics reads a few rollup rows whatever the period, never counting call logs" do
    get account_analytics_path(@account, days: 90)
    assert_response :success
    assert_equal 90, inertia.props[:growth].size

    queries = []
    callback = ->(*, payload) { queries << payload[:sql] unless payload[:name] == "SCHEMA" }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      get account_analytics_path(@account, days: 90)
    end
    assert_empty queries.grep(/FROM "(tool_invocations|memory_changes)"/)
    assert_operator queries.size, :<=, 12
  end

  test "a member removed since still shows with what their assistants did in the period" do
    Account::UsageDay.record(@grace, assistant: "ChatGPT", searches: 2)
    @grace.remove

    get account_analytics_path(@account)

    assert_equal [ [ "grace@example.com", 2 ], [ "ada@example.com", 0 ] ],
      inertia.props[:members].map { it.values_at(:name, :searches) }
  end

  test "an unknown period falls back to the default" do
    get account_analytics_path(@account, days: 5000)

    assert_equal Account::Analytics::DEFAULT_DAYS, inertia.props[:growth].size
  end

  private
  def write(title, text)
    @account.memories.create!(creator: @ada,
      body: "---\ntitle: #{title}\nkind: project\n---\n#{text}"
    )
  end
end
