require "application_system_test_case"

class SkillsTest < ApplicationSystemTestCase
  test "find a library skill by category and words, preview it, add it and remove it" do
    sign_in users(:ada)

    click_on "Skills"
    assert_text "No skills yet"
    click_on "Sales"
    within("#library") { assert_no_text "pr-review" }
    click_on "All"
    fill_in "Search skills", with: "pull request"
    within "#library" do
      assert_text "pr-review"
      assert_no_text "discovery-call-prep"
      click_on "Preview"
    end
    within "[role=dialog]" do
      assert_selector "h2", text: "Before you read the code"
      click_on "Add to account"
    end

    assert_selector "h1", text: "pr-review"
    assert_text "From the library"
    click_on "Skills", match: :first
    within("#skills") { assert_text "pr-review" }
    within("#library") { assert_link "Added" }

    within("#skills") { click_on "pr-review" }
    click_on "Remove"
    within("[role=alertdialog]") { click_on "Remove" }
    assert_text "Removed pr-review."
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
