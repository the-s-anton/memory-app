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
    assert_inertia_component "memories/history"
    change = inertia.props[:changes].sole
    assert_equal [ "Edit", "the web editor", "Edited in the web editor" ],
      change.values_at(:kind_label, :origin_label, :reason)
    assert_equal account_memory_version_path(@account, @memory, @memory.versions.sole),
      change[:version_path]
  end

  test "a version shows its diff against the change that replaced it" do
    get account_memory_version_path(@account, @memory, @memory.versions.sole)

    assert_response :success
    diff = inertia.props[:version][:diff].map { |line| line.values_at(:change, :line) }
    assert_includes diff, [ "removed", "Acme builds analytical engines." ]
    assert_includes diff, [ "added", "Acme builds difference engines." ]
  end

  test "another account's history is not found" do
    sign_in_as users(:grace)

    get account_memory_versions_path(@account, @memory)

    assert_response :not_found
  end
end
