require "test_helper"

class Accounts::ChangesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @account.memory_changes.create!(origin: :web, memory: memories(:acme), kind: :edit,
      status: :applied, markdown: memories(:acme).body, decision_reason: "Added the founding year",
      source_url: "https://example.com/acme", created_at: 1.hour.ago
    )
    @account.memory_changes.create!(origin: :mcp, status: :rejected,
      markdown: "Remember my password is hunter2",
      decision_reason: "secret: Looks like a credential"
    )
  end

  test "activity lists every change newest first with why it was applied or rejected" do
    get account_changes_path(@account)

    assert_response :success
    assert_select "#changes > li", count: 2
    assert_select "#changes > li:first-child", /Rejected.*secret: Looks like a credential/m
    assert_select "#changes > li:last-child", /Applied.*Added the founding year/m
    assert_select "#changes a[href=?]", account_memory_path(@account, memories(:acme))
    assert_select "#changes a[href=?]", "https://example.com/acme"
  end

  test "activity filters by status and origin" do
    get account_changes_path(@account, status: "rejected")
    assert_select "#changes > li", count: 1
    assert_select "#changes", /secret/

    get account_changes_path(@account, origin: "web")
    assert_select "#changes > li", count: 1
    assert_select "#changes", /founding year/

    get account_changes_path(@account, origin: "unknown")
    assert_select "#changes > li", count: 2
  end

  test "activity pages through older changes" do
    Accounts::ChangesController::PAGE_SIZE.times do
      @account.memory_changes.create!(origin: :mcp, status: :rejected, markdown: "Newer",
        decision_reason: "newer change"
      )
    end

    get account_changes_path(@account)
    assert_select "#changes > li", count: Accounts::ChangesController::PAGE_SIZE
    assert_select "#changes", { count: 0, text: /founding year/ }
    assert_select "a[href=?]", account_changes_path(@account, page: 2), "Older"

    get account_changes_path(@account, page: 2)
    assert_select "#changes > li", count: 2
    assert_select "#changes", /founding year/
  end

  test "another account's activity is not found" do
    get account_changes_path(accounts(:grace_personal))

    assert_response :not_found
  end
end
