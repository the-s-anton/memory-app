require "test_helper"

class Accounts::SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "settings offer the assistant prompt and the data export" do
    get account_settings_path(@account)

    assert_response :success
    assert_inertia_component "accounts/settings"
    assert_includes inertia.props[:setup][:prompt], setup_url
    assert_equal mcp_url, inertia.props[:setup][:mcp_url]
    assert_inertia_props download_path: account_download_path(@account)
  end

  test "another account's settings can't be opened" do
    get account_settings_path(accounts(:grace_personal))

    assert_response :not_found
  end
end
