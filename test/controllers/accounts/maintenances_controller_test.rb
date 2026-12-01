require "test_helper"

class Accounts::MaintenancesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "maintenance shows merged pages and what it decided about look-alike pages" do
    duplicate = create_memory("Acme Inc", "Acme again.")
    duplicate.merge_into(memories(:acme), origin: :maintenance)
    rails = create_memory("Rails", "A web framework.")
    ruby = create_memory("Ruby", "A language.")
    @account.memory_pair_decisions.record(rails, ruby, outcome: :distinct,
      reason: "A framework, not a language"
    )
    @account.update!(memories_maintained_at: 3.hours.ago)

    get account_maintenance_path(@account)

    assert_response :success
    assert_inertia_component "accounts/maintenance"
    assert_inertia_props maintained_ago: "about 3 hours ago"
    merge = inertia.props[:merges].sole
    assert_equal [ "Acme Inc", account_memory_path(@account, memories(:acme)) ],
      [ merge[:memory][:title], merge[:survivor][:path] ]
    decision = inertia.props[:decisions].sole
    assert_equal [ "Distinct", "A framework, not a language" ],
      decision.values_at(:outcome_label, :reason)
    assert_equal account_memory_path(@account, rails), decision[:memory][:path]
  end

  test "maintenance before its first run says so" do
    get account_maintenance_path(@account)

    assert_response :success
    assert_inertia_props maintained_ago: nil, merges: []
  end

  private
  def create_memory(title, text)
    @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: #{title}\nkind: company\n---\n#{text}\n"
    )
  end
end
