require "test_helper"

class MembershipTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:analytical_engine)
    @member = @account.memberships.create!(user: users(:grace), role: :member)
  end

  test "a removed member leaves the account but keeps the memories they wrote" do
    memory = @account.memories.create!(creator: @member,
      body: "---\ntitle: Roadmap\nkind: project\n---\nThe engine ships in spring.\n"
    )

    assert @member.remove

    assert @member.reload.removed?
    assert_not_includes @account.reload.users, users(:grace)
    assert_not_includes users(:grace).reload.accounts, @account
    assert_equal @member, memory.reload.creator
  end

  test "removing a member revokes connectors made from this account's URL" do
    application = OAuth::Application.create!(name: "Claude",
      redirect_uri: "https://claude.ai/api/mcp/auth_callback", confidential: false
    )
    bound = Doorkeeper::AccessToken.create!(application:, resource_owner_id: @member.user_id,
      account_id: @account.id, scopes: "memory:read", use_refresh_token: true
    )
    elsewhere = Doorkeeper::AccessToken.create!(application:, resource_owner_id: @member.user_id,
      account_id: accounts(:grace_personal).id, scopes: "memory:read"
    )

    assert @member.remove

    assert bound.reload.revoked?
    assert_not elsewhere.reload.revoked?
  end

  test "the last owner can't be removed" do
    owner = memberships(:ada_analytical_engine)

    assert_not owner.remove
    assert_includes owner.errors[:base], "An account needs at least one owner"
    assert_not owner.reload.removed?

    @member.update!(role: :owner)
    assert owner.remove
  end

  test "a removed member can be invited back, as a member" do
    @member.update!(role: :owner)
    @member.remove
    invitation = account_invitations(:grace_to_analytical_engine)

    assert_equal @member, Account::Invitation.accept(invitation.token, users(:grace))
    assert @member.reload.member?
    assert_not @member.removed?
    assert_includes @account.reload.users, users(:grace)
  end
end
