require "application_system_test_case"

class AccountsTest < ApplicationSystemTestCase
  test "sign up, sign in, create a second account and switch between them" do
    visit root_path
    click_on "Copy prompt"
    assert_button "Copied"
    click_on "Sign in with email"
    sign_in_with_emailed_link "linus@example.com"
    find("button[aria-controls=user-menu]").click
    click_on "Sign out"

    sign_in_with_emailed_link "linus@example.com"

    open_account_switcher
    click_on "New account"
    fill_in "Name", with: "Kernel"
    click_on "Create account"
    assert_selector "h1", text: "Kernel"

    open_account_switcher
    assert_selector "#account-switcher a[aria-current=page]", text: "Kernel"
    click_on "Personal"
    assert_selector "h1", text: "Personal"
  end

  test "the account switcher closes with Escape and returns focus to its button" do
    sign_in users(:ada)

    trigger = open_account_switcher
    assert_link "Analytical Engine"

    trigger.send_keys(:escape)
    assert_no_link "Analytical Engine"
    assert_selector "button[aria-controls=account-switcher][aria-expanded=false]"
    assert_equal "account-switcher",
      page.evaluate_script("document.activeElement.getAttribute('aria-controls')")
  end

  test "the header fits a phone screen" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
      width: 390, height: 1000, deviceScaleFactor: 1, mobile: true
    )
    sign_in users(:ada)
    click_on "Toggle sidebar"
    open_account_switcher

    assert_equal 390, page.evaluate_script("window.innerWidth")
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 390
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "the theme and the collapsed sidebar are remembered across pages" do
    sign_in users(:ada)

    click_on "Theme"
    click_on "Dark"
    assert_selector "html[data-theme=dark]"

    click_on "Toggle sidebar"
    assert_selector "[data-sidebar-state=collapsed]"

    click_on "Memories"
    assert_selector "html[data-theme=dark]"
    assert_selector "[data-sidebar-state=collapsed]"
  end

  private
  def sign_in(user)
    visit new_magic_link_path
    sign_in_with_emailed_link user.email_address
  end

  def sign_in_with_emailed_link(email_address)
    fill_in "Email address", with: email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"

    visit magic_link_path(token: MagicLink.where(email_address:).last.token)
    assert_text "Continue as #{email_address}"
    click_on "Sign in"
    assert_selector "h1", text: "Personal"
  end

  def open_account_switcher
    find("button[aria-controls=account-switcher]").tap do |trigger|
      trigger.click
      assert_selector "button[aria-controls=account-switcher][aria-expanded=true]"
    end
  end
end
