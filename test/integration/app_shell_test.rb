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
    assert_select "[data-sidebar-state=expanded]"

    cookies[LayoutHelper::SIDEBAR_COOKIE] = "collapsed"
    get account_memories_path(@account)
    assert_select "[data-sidebar-state=collapsed]"
  end

  test "the sidebar leads to settings and the person's menu signs out" do
    get account_root_path(@account)

    assert_select "nav[aria-label=Main] a[href=?]", account_settings_path(@account),
      text: "Settings"
    assert_select "nav[aria-label=Main] a", text: "Download all", count: 0
    assert_select "#user-menu", text: /#{users(:ada).email_address}/
    assert_select "#user-menu form[action=?]", session_path
  end

  test "the header names where the person is" do
    get account_memory_path(@account, memories(:acme))

    assert_select "nav[aria-label=Breadcrumb]" do
      assert_select "a[href=?]", account_root_path(@account), text: "Personal"
      assert_select "a[href=?]", account_memories_path(@account), text: "Memories"
      assert_select "[aria-current=page]", text: memories(:acme).title
    end
  end
end
