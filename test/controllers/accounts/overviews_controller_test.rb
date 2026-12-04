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
    @account.memory_changes.create!(origin: :mcp, status: :rejected,
      rejection_rule: "secret", markdown: "Jane's password",
      decision_reason: "secret: Looks like a credential"
    )
    duplicate = @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Acme Inc\nkind: company\n---\nAcme again.\n"
    )
    duplicate.merge_into(memories(:acme), origin: :maintenance)
    @account.update!(memories_maintained_at: 2.hours.ago)

    get account_root_path(@account)

    assert_response :success
    assert_inertia_component "accounts/overview"
    assert_equal "Personal", inertia.props[:shell][:account][:name]
    assert_equal({ "pages" => 2, "maintained_ago" => "about 2 hours ago" }, inertia.props[:stats])
    tiles = inertia.props[:tiles]
    assert_equal %w[ pages saves searches turned_away ], tiles.pluck(:key)
    assert_equal [ 2, 1 ], tiles.values_at(0, 3).pluck(:value)
    assert tiles.all? { |tile| tile[:series].size == 7 }, "each number has a week of daily values"
    assert_equal I18n.l(Date.current, format: :short), inertia.props[:days].last
    assert_equal [ "Jane Doe", "Acme" ], inertia.props[:recent_pages].pluck(:title)
    changes = inertia.props[:recent_changes]
    assert_equal 3, changes.size
    assert_equal "Merged into acme", changes.first[:reason],
      "references read as plain words outside a page"
    assert_equal [ "Looks like a credential", "New person from the conversation" ],
      changes.drop(1).map { |change| change[:reason] }.sort
    assert_no_inertia_prop :daily_counts, "the chart lives on Analytics"
  end

  test "account pages are encrypted in the browser's history, so Back after sign-out shows nothing" do
    get account_root_path(@account), headers: { "X-Inertia" => "true", "X-Inertia-Version" => ViteRuby.digest }

    assert response.parsed_body["encryptHistory"]
  end

  test "an account without memories shows only onboarding, tailored to it" do
    accounts(:analytical_engine).update!(onboarded_at: nil)

    get account_root_path(accounts(:analytical_engine))

    assert_response :success
    assert_inertia_component "accounts/onboarding"
    assert_no_inertia_prop :stats
    setup = inertia.props[:setup]
    assert_includes setup[:prompt], setup_url
    assert_not setup[:connected]
    assert_includes setup[:claude_code_command],
      "claude plugin marketplace add #{claude_code_marketplace_url}"
    cursor_query = URI.decode_www_form(URI(setup[:cursor_install_url]).query).to_h
    config = JSON.parse(Base64.decode64(cursor_query.fetch("config")))
    assert_equal({ "url" => mcp_url }, config)
  end

  test "onboarding names the assistant once it has connected" do
    accounts(:analytical_engine).update!(onboarded_at: nil)
    users(:ada).connect_assistant("ChatGPT")

    get account_root_path(accounts(:analytical_engine))

    assert inertia.props[:setup][:connected]
    assert_equal "ChatGPT", inertia.props[:setup][:assistant_name]
  end

  test "the prompt names no account: one connection reaches them all, each with its purpose" do
    sign_in_as users(:grace)
    accounts(:grace_personal).update!(onboarded_at: nil)

    get account_root_path(accounts(:grace_personal))

    assert_no_match "Personal", inertia.props[:setup][:prompt]
  end

  test "onboarding only connects an assistant: what an account is for lives in Settings" do
    accounts(:analytical_engine).update!(onboarded_at: nil)

    get account_root_path(accounts(:analytical_engine))

    assert_no_inertia_prop :purpose
  end

  test "the dashboard reads its counts from the account instead of counting pages and sources" do
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      get account_root_path(@account)
    end

    assert_empty queries.grep(/COUNT\(.*FROM "memories"|COUNT\(DISTINCT/)
    assert_equal @account.memories.active.count, inertia.props[:stats][:pages]
  end
end
