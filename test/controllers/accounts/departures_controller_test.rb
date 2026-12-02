require "test_helper"

class Accounts::DeparturesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:analytical_engine)
  end

  test "a member leaves a shared account and lands in their personal memory" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)

    post account_departure_path(@account)

    assert_redirected_to account_root_path(accounts(:grace_personal))
    assert_not_includes users(:grace).reload.accounts, @account
  end

  test "the last owner can't leave" do
    sign_in_as users(:ada)

    post account_departure_path(@account)

    assert_redirected_to account_settings_path(@account)
    assert_equal "An account needs at least one owner", flash[:alert]
    assert_includes users(:ada).reload.accounts, @account
  end

  test "nobody leaves their personal account" do
    sign_in_as users(:ada)

    post account_departure_path(accounts(:ada_personal))

    assert_response :forbidden
  end
end
