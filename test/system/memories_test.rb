require "application_system_test_case"

class MemoriesTest < ApplicationSystemTestCase
  test "write a memory, link it, edit it and restore the earlier version" do
    sign_in users(:ada)

    click_on "New memory"
    fill_in "Markdown", with: "---\ntitle: Jane Doe\nkind: person\n---\nJane is CTO at [[acme]].\n"
    click_on "Save memory"

    assert_selector "h1", text: "Jane Doe"
    assert_link "acme"

    click_on "Edit"
    fill_in "Markdown", with: "---\ntitle: Jane Doe\nkind: person\n---\nJane is CEO at [[acme]].\n"
    click_on "Save memory"
    assert_text "Jane is CEO at"

    click_on "History"
    click_on "See what changed"
    assert_selector "del", text: "Jane is CTO at [[acme]]."
    click_on "Restore this version"
    within("[role=alertdialog]") { click_on "Restore" }

    assert_text "Version restored."
    assert_text "Jane is CTO at"
  end

  test "a rejected edit shows the rule and keeps what was typed" do
    sign_in users(:ada)
    visit edit_account_memory_path(accounts(:ada_personal), memories(:acme))

    fill_in "Markdown", with: "---\ntitle: Acme\nkind: company\n---\nThe admin password: hunter2\n"
    click_on "Save memory"

    assert_text "secret"
    assert_field "Markdown", with: /hunter2/
  end

  test "search the account and open the index" do
    embed_synthetically(memories(:acme), synthetic_vector(1))
    stub_embeddings("engines" => synthetic_vector(1))
    sign_in users(:ada)

    find("#sidebar-search").set("engines\n")

    within "#search-results" do
      assert_selector "mark", text: "engines"
      assert_text "Keyword and meaning"
    end

    click_on "Clear search"
    click_on "Index"
    assert_selector "pre", text: "acme · company · Acme · Acme builds analytical engines."
  end

  private
  def sign_in(user)
    visit new_magic_link_path
    fill_in "Email address", with: user.email_address
    click_on "Email me a sign-in link"
    assert_text "Check your email"
    visit magic_link_path(token: MagicLink.where(email_address: user.email_address).last.token)
    click_on "Sign in"
    assert_selector "h1", text: "Personal"
  end
end
