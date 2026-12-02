require "test_helper"

class Accounts::SuggestionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @jane = @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Jane Doe\nkind: person\n---\nJane is CTO at Acme.\n"
    )
  end

  test "suggestions match pages as you type, by the start of a word, without calling a model" do
    get account_suggestions_path(@account, q: "ja"), as: :json

    assert_response :success
    assert_equal [ [ "Jane Doe", "Person", account_memory_path(@account, @jane) ] ],
      response.parsed_body["pages"].map { it.values_at("title", "kind_label", "path") }
  end

  test "an empty query suggests the recently updated pages" do
    get account_suggestions_path(@account), as: :json

    assert_equal [ "Jane Doe", "Acme" ], response.parsed_body["pages"].pluck("title")
  end

  test "another account's pages are never suggested" do
    get account_suggestions_path(accounts(:grace_personal), q: "compiler"), as: :json

    assert_response :not_found
  end

  test "suggestions include the account's skills and library skills by name or description" do
    @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "b"
    )
    create_library_skill("call-prep", category: "sales", description: "Prepare for a review call.")
    create_library_skill("debug")

    get account_suggestions_path(@account, q: "review"), as: :json

    assert_equal [
      [ "pr-review", account_skill_path(@account, "pr-review"), false ],
      [ "call-prep", account_library_skill_path(@account, "call-prep"), true ]
    ],
      response.parsed_body["skills"].map { it.values_at("name", "path", "library") }
  end

  test "an empty query suggests no skills" do
    get account_suggestions_path(@account), as: :json

    assert_empty response.parsed_body["skills"]
  end
end
