require "application_system_test_case"

class AccountsTest < ApplicationSystemTestCase
  test "sign up, sign in, create a shared account, invite someone and switch accounts" do
    visit root_path
    click_on "Copy prompt"
    assert_button "Copied"
    click_on "Get started", match: :first
    sign_in_with_emailed_link "linus@example.com"
    open_account_switcher
    click_on "Sign out"

    sign_in_with_emailed_link "linus@example.com"

    open_account_switcher
    click_on "New account"
    fill_in "Name", with: "Kernel"
    click_on "Create account"
    assert_selector "h1", text: "Settings"
    assert_selector "h2", text: "Members"
    fill_in "Email address", with: "ada@example.com"
    click_on "Send invitation"
    within "#invitations" do
      assert_text "ada@example.com"
      click_on "Resend"
    end
    assert_text "Invitation sent to ada@example.com again."

    open_account_switcher
    assert_selector "[role=menu] a[aria-current=page]", text: "Kernel"
    click_on "Personal"
    assert_selector "[aria-label='Switch account']", text: "Personal"
  end

  test "every settings section opens from the section navigation" do
    sign_in users(:ada)
    open_account_switcher
    click_on "Settings"
    assert_selector "h2", text: "Account"

    %w[ Members Assistants Data Profile ].each do |section|
      within("nav[aria-label='Settings sections']") { click_on section, match: :first }
      assert_selector "h2", text: section
    end
  end

  test "an owner deletes a shared account after typing its name" do
    sign_in users(:ada)
    visit account_settings_path(accounts(:analytical_engine))

    click_on "Delete"
    within("[role=alertdialog]") do
      assert_button "Delete account", disabled: true
      fill_in "Type Analytical Engine to confirm", with: "Analytical Engine"
      click_on "Delete account"
    end

    assert_text "Analytical Engine was deleted."
    assert_selector "h1", text: "Home"
    assert_selector "[aria-label='Switch account']", text: "Personal"
  end

  test "the account switcher closes with Escape and returns focus to its button" do
    sign_in users(:ada)

    trigger = open_account_switcher
    assert_link "Analytical Engine"

    find("[role=menu]").send_keys(:escape)
    assert_no_link "Analytical Engine"
    assert_equal "false", trigger["aria-expanded"]
    assert_equal "Switch account",
      page.evaluate_script("document.activeElement.getAttribute('aria-label')")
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

    click_on "Switch account"
    find("[role=menuitem]", text: "Theme").click
    # Rest the pointer on the item before clicking: a pointer that sweeps across the menu on
    # its way can close the submenu first (Radix's pointer grace area).
    find("[role=menuitemradio]", text: "Dark").hover.click
    assert_selector "html[data-theme=dark]"

    click_on "Toggle sidebar"
    assert_selector "[data-slot=sidebar][data-state=collapsed]"

    click_on "Memories"
    assert_selector "h1", text: "Memories"
    assert_selector "html[data-theme=dark]"
    assert_selector "[data-slot=sidebar][data-state=collapsed]"

    visit current_path
    assert_selector "html[data-theme=dark]"
    assert_selector "[data-slot=sidebar][data-state=collapsed]"
  end

  private
  def sign_in(user)
    visit new_session_path
    sign_in_with_emailed_link user.email_address
  end

  def sign_in_with_emailed_link(email_address)
    fill_in "Email address", with: email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"

    visit session_magic_link_path(token: MagicLink.where(email_address:).last.token)
    assert_text "Continue as #{email_address}"
    click_on "Sign in"
    assert_selector "[data-slot=sidebar-inset] h1"
  end

  def open_account_switcher
    find("button[aria-label='Switch account']").tap do |trigger|
      trigger.click
      assert_selector "[role=menu]"
    end
  end
end
