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

  test "accepting makes the signed-in invitee a member once, leaving their other accounts" do
    invitation = account_invitations(:grace_to_analytical_engine)

    assert Account::Invitation.accept(invitation.token, users(:grace)).member?
    assert_equal [ accounts(:analytical_engine), accounts(:grace_personal) ].sort_by(&:id),
      users(:grace).accounts.sort_by(&:id)
    assert invitation.reload.accepted_at
    assert_nil Account::Invitation.accept(invitation.token, users(:grace))
  end

  test "a member can't be invited again at another of their addresses" do
    users(:ada).email_addresses.create!(email_address: "ada@engines.example")
    invitation = @account.invitations.build(inviter: @owner, email_address: "ada@engines.example")

    assert_not invitation.valid?
    assert_includes invitation.errors[:email_address], "already belongs to a member"
  end

  test "an invitation to any of a person's addresses reaches them" do
    users(:grace).email_addresses.create!(email_address: "grace@navy.example")
    invitation = @account.invitations.create!(inviter: @owner, email_address: "grace@navy.example")

    assert invitation.for?(users(:grace))
    assert Account::Invitation.accept(invitation.token, users(:grace)).member?
  end

  test "only the invited address can accept" do
    invitation = account_invitations(:grace_to_analytical_engine)

    assert_nil Account::Invitation.accept(invitation.token, users(:ada))
    assert_nil invitation.reload.accepted_at
  end

  test "an expired invitation can't be accepted" do
    invitation = account_invitations(:grace_to_analytical_engine)
    invitation.update_columns(sent_at: (Account::Invitation::EXPIRES_IN + 1.minute).ago)

    assert_nil Account::Invitation.accept(invitation.token, users(:grace))
    assert_not users(:grace).accounts.include?(@account)
  end

  test "someone with a pending invitation can't be invited twice" do
    invitation = @account.invitations.build(inviter: @owner, email_address: "Grace@example.com")

    assert_not invitation.valid?
    assert_includes invitation.errors[:email_address],
      "already has an invitation. Send it again below."
  end

  test "sending an invitation again emails the same link and restarts its expiry" do
    invitation = account_invitations(:grace_to_analytical_engine)
    invitation.update_columns(sent_at: (Account::Invitation::EXPIRES_IN - 1.hour).ago)

    assert_enqueued_emails 1 do
      invitation.resend
    end

    travel 2.hours
    assert Account::Invitation.accept(invitation.token, users(:grace))
  end
end
