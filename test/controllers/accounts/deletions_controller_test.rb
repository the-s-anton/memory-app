require "test_helper"

class Accounts::DeletionsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @account = accounts(:analytical_engine)
  end

  test "an owner deletes a shared account by typing its name, and everyone loses it at once" do
    @account.memberships.create!(user: users(:grace), role: :member)
    token = connector_token(memberships(:ada_analytical_engine))
    sign_in_as users(:ada)

    assert_enqueued_with(job: Account::PurgeJob, args: [ @account ]) do
      post account_deletion_path(@account), params: { confirmation: "Analytical Engine" }
    end

    assert_redirected_to account_root_path(accounts(:ada_personal))
    assert_equal "Analytical Engine was deleted.", flash[:notice]
    assert @account.reload.deleted?
    get account_root_path(@account)
    assert_response :not_found
    assert_not_includes users(:grace).reload.accounts, @account
    mcp_call(@account, token, "tools/list")
    assert_response :unauthorized
  end

  test "the typed name must match" do
    sign_in_as users(:ada)

    assert_no_enqueued_jobs do
      post account_deletion_path(@account), params: { confirmation: "analytical" }
    end

    assert_redirected_to account_settings_path(@account)
    follow_redirect!
    assert_equal [ "Type Analytical Engine to confirm" ], inertia.props[:errors][:confirmation]
    assert_not @account.reload.deleted?
  end

  test "members and personal accounts can't be deleted" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)
    post account_deletion_path(@account), params: { confirmation: "Analytical Engine" }
    assert_response :forbidden

    post account_deletion_path(accounts(:grace_personal)), params: { confirmation: "Personal" }
    assert_response :forbidden
    assert_not accounts(:grace_personal).reload.deleted?
  end
end
