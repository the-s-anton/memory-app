require "test_helper"

class Accounts::PurposesControllerTest < ActionDispatch::IntegrationTest
  test "an owner says what a shared account is for" do
    sign_in_as users(:ada)
    account = accounts(:analytical_engine)

    patch account_purpose_path(account),
      params: { account: { purpose: " The engine project: designs, people and decisions " } }

    assert_redirected_to account_settings_path(account)
    assert_equal "The engine project: designs, people and decisions", account.reload.purpose
  end

  test "a person says what their personal account is for, though it keeps its name" do
    sign_in_as users(:ada)
    account = accounts(:ada_personal)

    patch account_purpose_path(account),
      params: { account: { purpose: "My life and side projects" } }

    assert_equal "My life and side projects", account.reload.purpose
  end

  test "a member who isn't an owner can't change it" do
    account = accounts(:analytical_engine)
    account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)

    patch account_purpose_path(account), params: { account: { purpose: "Something else" } }

    assert_response :forbidden
    assert_empty account.reload.purpose
  end

  test "a purpose too long for every assistant's instructions is shown with its error" do
    sign_in_as users(:ada)
    account = accounts(:analytical_engine)

    patch account_purpose_path(account), params: { account: { purpose: "x" * 1000 } }

    follow_redirect!
    assert inertia.props[:errors][:purpose].present?
  end
end
