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
    assert_select "p", /Last run about 3 hours ago/
    assert_select "#merges li", /Acme Inc.*merged into.*Acme/m
    assert_select "#merges a[href=?]", account_memory_path(@account, memories(:acme))
    assert_select "#pair-decisions li", /Distinct.*A framework, not a language/m
    assert_select "#pair-decisions a[href=?]", account_memory_path(@account, rails)
  end

  test "maintenance before its first run says so" do
    get account_maintenance_path(@account)

    assert_response :success
    assert_select "p", /hasn't run yet/
    assert_select "#merges", count: 0
  end

  private
  def create_memory(title, text)
    @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: #{title}\nkind: company\n---\n#{text}\n"
    )
  end
end
