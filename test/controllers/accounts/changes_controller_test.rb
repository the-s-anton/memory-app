require "test_helper"

class Accounts::ChangesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @account.memory_changes.create!(origin: :maintenance, memory: memories(:acme), kind: :edit,
      status: :applied, markdown: memories(:acme).body, decision_reason: "Added the founding year",
      source_url: "https://example.com/acme", created_at: 1.hour.ago
    )
    @account.memory_changes.create!(origin: :mcp, status: :rejected, rejection_rule: "secret",
      markdown: "Remember my password is hunter2",
      decision_reason: "secret: Looks like a credential"
    )
  end

  test "activity lists every change newest first with why it was applied or rejected" do
    get account_changes_path(@account)

    assert_response :success
    assert_inertia_component "accounts/activity"
    rejected, applied = inertia.props[:changes]
    assert_equal [ "Turned away", "Looks like a credential" ],
      rejected.values_at(:status_label, :reason)
    assert_equal [ "Saved", "Added the founding year" ], applied.values_at(:status_label, :reason)
    assert_equal [ "All", "Checking", "Saved", "Turned away" ],
      inertia.props[:status_filters].pluck(:label).sort
    assert_equal account_memory_path(@account, memories(:acme)), applied[:memory][:path]
    assert_equal "https://example.com/acme", applied[:source_url]
  end

  test "activity filters by status and origin" do
    get account_changes_path(@account, status: "rejected")
    assert_equal [ "Looks like a credential" ], reasons
    assert_equal "rejected", inertia.props[:status_filters].find { |filter|
      filter[:current]
    }[:value]

    get account_changes_path(@account, origin: "maintenance")
    assert_equal [ "Added the founding year" ], reasons

    get account_changes_path(@account, origin: "unknown")
    assert_equal 2, reasons.size
  end

  test "origin filters offer only the places changes still come from" do
    get account_changes_path(@account)

    assert_equal [ "All sources", "Assistants", "Nightly upkeep" ],
      inertia.props[:origin_filters].pluck(:label)
  end

  test "activity pages through older changes" do
    Accounts::ChangesController::PAGE_SIZE.times do
      unit_of_work do
        @account.memory_changes.create!(origin: :mcp, status: :rejected,
          rejection_rule: "secret", markdown: "Newer",
          decision_reason: "newer change"
        )
      end
    end

    get account_changes_path(@account)
    assert_equal Accounts::ChangesController::PAGE_SIZE, reasons.size
    assert_not_includes reasons, "Added the founding year"
    assert_equal account_changes_path(@account, page: 2), inertia.props[:pagination][:next_path]

    get account_changes_path(@account, page: 2)
    assert_equal 2, reasons.size
    assert_includes reasons, "Added the founding year"
  end

  test "another account's activity is not found" do
    get account_changes_path(accounts(:grace_personal))

    assert_response :not_found
  end

  private
  def reasons
    inertia.props[:changes].map { |change| change[:reason] }
  end
end
