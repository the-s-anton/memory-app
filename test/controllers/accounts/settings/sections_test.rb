require "test_helper"

class Accounts::Settings::SectionsTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "the assistants section offers the assistant prompt" do
    get account_settings_assistants_path(@account)

    assert_inertia_component "accounts/settings/assistants"
    assert_includes inertia.props[:setup][:prompt], setup_url
    assert_equal mcp_url, inertia.props[:setup][:mcp_url]
  end

  test "the data section offers the export" do
    get account_settings_data_path(@account)

    assert_inertia_component "accounts/settings/data"
    assert_inertia_props download_path: account_download_path(@account)
  end

  test "the profile section shows who is signed in" do
    get account_settings_profile_path(@account)

    assert_inertia_component "accounts/settings/profile"
    assert_equal [ { "email_address" => "ada@example.com", "primary" => true } ],
      inertia.props[:email_addresses].map { it.slice(:email_address, :primary) }
  end
end
