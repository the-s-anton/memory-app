require "test_helper"

class Accounts::SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:analytical_engine)
  end

  test "settings open on the account section, with every section in the navigation" do
    sign_in_as users(:ada)

    get account_settings_path(@account)

    assert_response :success
    assert_inertia_component "accounts/settings/account"
    assert_equal [
      [ "Account", account_settings_path(@account) ],
      [ "Members", account_settings_members_path(@account) ],
      [ "Assistants", account_settings_assistants_path(@account) ],
      [ "Data", account_settings_data_path(@account) ],
      [ "Profile", account_settings_profile_path(@account) ]
    ], inertia.props[:sections].map { |section| section.values_at(:label, :path) }
    assert_inertia_props name: "Analytical Engine", update_path: account_settings_path(@account),
      leave_path: account_departure_path(@account), delete_path: account_deletion_path(@account)
  end

  test "an owner renames a shared account" do
    sign_in_as users(:ada)

    patch account_settings_path(@account), params: { account: { name: " Difference Engine " } }

    assert_redirected_to account_settings_path(@account)
    assert_equal "Difference Engine", @account.reload.name
  end

  test "a blank name is shown with its error" do
    sign_in_as users(:ada)

    patch account_settings_path(@account), params: { account: { name: " " } }

    follow_redirect!
    assert_equal [ "Name can't be blank" ], inertia.props[:errors][:name]
    assert_equal "Analytical Engine", @account.reload.name
  end

  test "members and personal accounts can't be renamed" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)
    get account_settings_path(@account)
    assert_inertia_props update_path: nil, delete_path: nil
    patch account_settings_path(@account), params: { account: { name: "Mine" } }
    assert_response :forbidden

    get account_settings_path(accounts(:grace_personal))
    assert_inertia_props update_path: nil, leave_path: nil, delete_path: nil
    patch account_settings_path(accounts(:grace_personal)), params: { account: { name: "Mine" } }
    assert_response :forbidden
  end

  test "another account's settings can't be opened" do
    sign_in_as users(:ada)

    get account_settings_path(accounts(:grace_personal))

    assert_response :not_found
  end
end
