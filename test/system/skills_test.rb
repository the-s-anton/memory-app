require "application_system_test_case"

class SkillsTest < ApplicationSystemTestCase
  test "find an imported skill from search, see its source and remove it" do
    accounts(:ada_personal).skills.create!(name: "pdf", category: "writing",
      description: "Work with PDF files.", body: "1. Open the file.",
      source_url: "https://github.com/anthropics/skills/blob/main/skills/pdf/SKILL.md",
      license: "Apache-2.0"
    )
    sign_in users(:ada)

    click_on "Search memory"
    fill_in "Search memory", with: "pdf files"
    within("[role=dialog]") { find("[role=option]", text: "Work with PDF files").click }

    assert_selector "h1", text: "pdf"
    assert_link "github.com/anthropics/skills/blob/main/skills/pdf/SKILL.md"
    assert_text "Apache-2.0"

    click_on "Remove"
    within("[role=alertdialog]") { click_on "Remove" }
    assert_text "Removed pdf."
    assert_text "No skills yet"
    assert_text "import a skill from a link"
    assert_button "Copy prompt"
  end

  private
  def sign_in(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"
    token = MagicLink.where(email_address: user.email_address).last.token
    visit session_magic_link_path(token:)
    click_on "Sign in"
    assert_selector "h1", text: "Home"
  end
end
