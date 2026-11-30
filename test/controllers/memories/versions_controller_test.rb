require "test_helper"

class Memories::VersionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @memory = memories(:acme)
    @memory.update!(body: @memory.body.sub("analytical", "difference"))
  end

  test "the history lists the page's versions" do
    get account_memory_versions_path(@account, @memory)

    assert_response :success
    assert_select "h1", /History/
    assert_select "li a[href=?]",
      account_memory_version_path(@account, @memory, @memory.versions.sole)
  end

  test "a version shows its diff against the change that replaced it" do
    get account_memory_version_path(@account, @memory, @memory.versions.sole)

    assert_response :success
    assert_select "del", "Acme builds analytical engines."
    assert_select "ins", "Acme builds difference engines."
  end

  test "another account's history is not found" do
    sign_in_as users(:grace)

    get account_memory_versions_path(@account, @memory)

    assert_response :not_found
  end
end
