require "test_helper"

class Memories::VersionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @memory = memories(:acme)
    @account.memory_changes.submit(origin: :web, kind: :edit, target_slug: @memory.slug,
      submitted_by: memberships(:ada_personal),
      markdown: @memory.body.sub("analytical", "difference")
    )
  end

  test "the history lists each change with its origin, decision and reason" do
    get account_memory_versions_path(@account, @memory)

    assert_response :success
    assert_select "h1", /History/
    assert_select "#changes li", /Edit.*web editor.*Edited in the web editor/m
    assert_select "#changes li a[href=?]",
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
