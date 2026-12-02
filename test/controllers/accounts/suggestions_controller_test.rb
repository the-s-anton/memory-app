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
end
