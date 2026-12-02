require "application_system_test_case"

class SkillsTest < ApplicationSystemTestCase
  test "find a library skill by category and from search, add it and remove it" do
    create_library_skill("code-review", description: "Reviews a pull request against team rules.")
    create_library_skill("call-prep", category: "sales", description: "Prepares a discovery call.")
    sign_in users(:ada)

    click_on "Skills"
    assert_text "No skills yet"
    find("#skill-category").click
    find("[role=option]", text: "Sales").click
    within "#library" do
      assert_text "call-prep"
      assert_no_text "code-review"
    end

    click_on "Search memory"
    fill_in "Search memory", with: "pull request"
    within("[role=dialog]") { find("[role=option]", text: "code-review").click }

    assert_selector "h1", text: "code-review"
    assert_text "Apache-2.0"
    click_on "Add to account"

    assert_selector "h1", text: "code-review"
    assert_text "From the library"
    click_on "Skills", match: :first
    within("#skills") { assert_text "code-review" }

    within("#skills") { click_on "code-review" }
    click_on "Remove"
    within("[role=alertdialog]") { click_on "Remove" }
    assert_text "Removed code-review."
    assert_text "No skills yet"
  end

  private
  def sign_in(user)
    visit new_magic_link_path
    fill_in "Email address", with: user.email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"
    visit magic_link_path(token: MagicLink.where(email_address: user.email_address).last.token)
    click_on "Sign in"
    assert_selector "h1", text: "Home"
  end
end
