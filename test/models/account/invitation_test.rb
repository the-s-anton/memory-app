require "test_helper"

class Account::InvitationTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    @account = accounts(:analytical_engine)
    @owner = memberships(:ada_analytical_engine)
  end

  test "an owner's invitation emails the one-time link" do
    invitation = nil
    assert_enqueued_emails 1 do
      invitation = @account.invitations.create!(inviter: @owner, email_address: " New@Example.com ")
    end
    assert_equal "new@example.com", invitation.email_address
  end

  test "personal accounts can't take invitations" do
    invitation = accounts(:ada_personal).invitations.build(inviter: memberships(:ada_personal),
      email_address: "new@example.com"
    )

    assert_not invitation.valid?
    assert_includes invitation.errors[:base], "Personal accounts can't have other members"
  end

  test "only an owner of the account can invite" do
    member = @account.memberships.create!(user: users(:grace), role: :member)

    assert_not @account.invitations.build(inviter: member, email_address: "new@example.com").valid?
    assert_not @account.invitations.build(inviter: memberships(:grace_personal),
      email_address: "new@example.com"
    ).valid?
  end

  test "an existing member can't be invited again" do
    invitation = @account.invitations.build(inviter: @owner, email_address: "ADA@example.com")

    assert_not invitation.valid?
    assert_includes invitation.errors[:email_address], "already belongs to a member"
  end

  test "accepting makes the invitee a member once, signing up a new person" do
    invitation = @account.invitations.create!(inviter: @owner, email_address: "new@example.com")

    user = Account::Invitation.accept(invitation.token)

    assert_equal "new@example.com", user.email_address
    assert user.memberships.find_by!(account: @account).member?
    assert invitation.reload.accepted_at
    assert_nil Account::Invitation.accept(invitation.token)
  end

  test "accepting adds an existing person without touching their other accounts" do
    user = Account::Invitation.accept(account_invitations(:grace_to_analytical_engine).token)

    assert_equal users(:grace), user
    assert_equal [ accounts(:analytical_engine), accounts(:grace_personal) ].sort_by(&:id),
      user.accounts.sort_by(&:id)
  end

  test "an expired invitation can't be accepted" do
    invitation = account_invitations(:grace_to_analytical_engine)
    invitation.update_columns(created_at: (Account::Invitation::EXPIRES_IN + 1.minute).ago)

    assert_nil Account::Invitation.accept(invitation.token)
    assert_not users(:grace).accounts.include?(@account)
  end
end
