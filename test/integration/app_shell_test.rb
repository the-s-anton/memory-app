require "test_helper"

class AppShellTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "the theme the person chose is rendered on the page, so it never flashes" do
    cookies[LayoutHelper::THEME_COOKIE] = "dark"
    get account_root_path(@account)
    assert_select "html[data-theme=dark]"

    cookies[LayoutHelper::THEME_COOKIE] = "sepia"
    get account_root_path(@account)
    assert_select "html[data-theme=system]"
  end

  test "the sidebar stays collapsed across pages and live refreshes once collapsed" do
    get account_root_path(@account)
    assert_equal true, inertia.props[:shell][:sidebar_open]

    cookies[LayoutHelper::SIDEBAR_COOKIE] = "false"
    get account_memories_path(@account)
    assert_equal false, inertia.props[:shell][:sidebar_open]
  end

  test "the shell leads to the account's pages and the person's menu signs out" do
    get account_root_path(@account)

    shell = inertia.props[:shell]
    assert_equal users(:ada).email_address, shell[:user][:email_address]
    assert_equal session_path, shell[:sign_out_path]
    assert_equal account_settings_path(@account), shell[:account][:paths][:settings]
    assert_equal account_settings_assistants_path(@account), shell[:account][:paths][:connect]
    assert_not shell[:account][:paths].key?(:members), "members live in settings, not the sidebar"
    assert_equal({ "Personal" => true, "Analytical Engine" => false },
      shell[:accounts].to_h { |account| account.values_at(:name, :current) }
    )
  end
end
