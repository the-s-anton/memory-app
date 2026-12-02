require "application_system_test_case"

class MemoriesTest < ApplicationSystemTestCase
  test "read a page and see what each change did in its history; nothing to edit" do
    memory = memories(:acme)
    accounts(:ada_personal).memory_changes.submit(origin: :web, kind: :edit,
      target_slug: memory.slug, submitted_by: memberships(:ada_personal),
      markdown: memory.body.sub("analytical", "difference")
    )
    sign_in users(:ada)

    visit account_memory_path(accounts(:ada_personal), memory)
    assert_text "Acme builds difference engines."
    assert_no_link "Edit"
    assert_no_link "New memory"

    click_on "History"
    within "[role=dialog]" do
      assert_text "Edit from the web editor"
      assert_selector "del", text: "Acme builds analytical engines."
      assert_selector "ins", text: "Acme builds difference engines."
      assert_no_button "Restore"
    end
  end

  test "search the account and open the index" do
    embed_synthetically(memories(:acme), synthetic_vector(1))
    stub_embeddings("engines" => synthetic_vector(1))
    sign_in users(:ada)

    click_on "Search memory"
    within "[role=dialog]" do
      assert_selector "[role=option]", text: "Acme", wait: 5
      find("input[aria-label='Search memory']").set("acm")
      assert_selector "[role=option]", text: "Acme builds analytical engines."
      find("input[aria-label='Search memory']").set("engines")
      find("[role=option]", text: "Search everything for “engines”").click
    end

    within "#search-results" do
      assert_selector "mark", text: "engines"
      assert_text "Keyword and meaning"
    end

    click_on "Clear search"
    click_on "What assistants see"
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
    assert_selector "h1", text: "Home"
    assert_selector "[aria-label='Switch account']", text: "Personal"
  end
end
