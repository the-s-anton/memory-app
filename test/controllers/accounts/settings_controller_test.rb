require "test_helper"

class Accounts::SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "settings offer the assistant prompt and the data export" do
    get account_settings_path(@account)

    assert_response :success
    assert_select "h1", "Settings"
    assert_select "#assistant-prompt",
      text: /#{Regexp.escape(setup_url)}.*#{Regexp.escape(mcp_url)}/m
    assert_select "button[data-action='clipboard#copy']", "Copy prompt"
    assert_select "#export a[href=?]", account_download_path(@account)
  end

  test "another account's settings can't be opened" do
    get account_settings_path(accounts(:grace_personal))

    assert_response :not_found
  end
end
