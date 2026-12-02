require "test_helper"
require "ruby_llm/test_helper"

# Milestone 7's "Done when": a second person invited to a work account can search and add
# memories there, use it from Claude through that account's connector, and sees nothing from
# the inviter's personal account.
class InvitedMemberTest < ActionDispatch::IntegrationTest
  include RubyLLM::TestHelper

  setup do
    @work = accounts(:analytical_engine)
    @work.memories.create!(creator: memberships(:ada_analytical_engine),
      body: "---\ntitle: Roadmap\nkind: project\n---\nThe engine ships in spring.\n"
    )
    stub_embedding_outage
  end

  test "an invited member works in the work account only, on the web and through the connector" do
    sign_in_as users(:ada)
    post account_invitations_path(@work),
      params: { account_invitation: { email_address: "new@example.com" } }
    sign_out
    invitation = @work.invitations.find_by!(email_address: "new@example.com")

    post session_path, params: { magic_link: { email_address: "new@example.com" } }
    post session_magic_link_path,
      params: { token: MagicLink.find_by!(email_address: "new@example.com").token }
    post invitation_acceptance_path, params: { token: invitation.token }
    invitee = User.find_by!(email_address: "new@example.com")
    membership = invitee.memberships.find_by!(account: @work)
    assert membership.member?

    get account_memories_path(@work, q: "engine")
    assert_includes inertia.props[:search][:results].map { |result|
      result[:memory][:title]
    }, "Roadmap"

    get account_root_path(accounts(:ada_personal))
    assert_response :not_found
    get account_memory_path(accounts(:ada_personal), memories(:acme))
    assert_response :not_found

    token = connector_token(membership)
    result = call_tool(@work, token, "memories_index")["result"]
    index = result.dig("structuredContent", "accounts").sole.fetch("index")
    assert_includes index, "Roadmap"
    assert_not_includes index, "Acme"

    markdown = "---\ntitle: Jane Doe\nkind: person\n---\nJane leads the engine pilot.\n"
    stub_replies({
      decision: "create",
      target_slug: nil,
      markdown: markdown,
      reason: "New person",
      confidence: 0.9
    }.to_json
                )
    result = call_tool(@work, token, "memories_save", { markdown: markdown })["result"]
    assert_equal "applied", result.dig("structuredContent", "status")
    assert_equal membership, @work.memories.find_by!(slug: "jane-doe").creator

    call_tool(accounts(:ada_personal), token, "memories_index")
    assert_response :unauthorized
  end
end
