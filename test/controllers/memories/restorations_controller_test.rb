require "test_helper"

class Memories::RestorationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
    @memory = memories(:acme)
    @memory.update!(body: @memory.body.sub("analytical", "difference"))
  end

  test "restoring a version brings it back as a new change" do
    post account_memory_restorations_path(@account, @memory),
      params: { version_id: @memory.versions.sole.id }

    assert_redirected_to account_memory_path(@account, @memory)
    assert_equal "Acme builds analytical engines.", @memory.reload.summary
    assert_equal 2, @memory.versions.count
    restoration = @memory.memory_changes.sole
    assert_equal [ "web", "edit", memberships(:ada_personal) ],
      [ restoration.origin, restoration.kind, restoration.submitted_by ]
    assert_match(/\ARestored the version from /, restoration.decision_reason)
  end

  test "a version of another memory cannot be restored here" do
    other = @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: Other\nkind: note\n---\nOne."
    )
    other.update!(body: other.body.sub("One.", "Two."))

    post account_memory_restorations_path(@account, @memory),
      params: { version_id: other.versions.sole.id }

    assert_response :not_found
  end
end
