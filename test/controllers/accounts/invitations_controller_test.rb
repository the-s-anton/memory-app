require "test_helper"

class Accounts::InvitationsControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @account = accounts(:analytical_engine)
  end

  test "an owner sees members and pending invitations" do
    sign_in_as users(:ada)

    get account_invitations_path(@account)

    assert_response :success
    assert_select "#members li", /ada@example\.com.*Owner/m
    assert_select "#invitations li", /grace@example\.com/
    assert_select "form[action=?]", account_invitations_path(@account)
  end

  test "an owner invites by email" do
    sign_in_as users(:ada)

    assert_enqueued_emails 1 do
      post account_invitations_path(@account),
        params: { account_invitation: { email_address: "new@example.com" } }
    end

    assert_redirected_to account_invitations_path(@account)
    assert @account.invitations.exists?(email_address: "new@example.com",
      inviter: memberships(:ada_analytical_engine)
    )
  end

  test "an invalid invitation is shown with its error" do
    sign_in_as users(:ada)

    post account_invitations_path(@account),
      params: { account_invitation: { email_address: "ada@example.com" } }

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /already belongs to a member/
  end

  test "an owner withdraws a pending invitation" do
    sign_in_as users(:ada)

    delete account_invitation_path(@account, account_invitations(:grace_to_analytical_engine))

    assert_redirected_to account_invitations_path(@account)
    assert_not Account::Invitation.exists?(account_invitations(:grace_to_analytical_engine).id)
  end

  test "a member sees who belongs but can't invite" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)

    get account_invitations_path(@account)
    assert_response :success
    assert_select "#members li", count: 2
    assert_select "#invitations", count: 0
    assert_select "form[action=?]", account_invitations_path(@account), count: 0

    post account_invitations_path(@account),
      params: { account_invitation: { email_address: "new@example.com" } }
    assert_response :forbidden

    delete account_invitation_path(@account, account_invitations(:grace_to_analytical_engine))
    assert_response :forbidden
  end

  test "a personal account says it can't have other members" do
    sign_in_as users(:ada)

    get account_invitations_path(accounts(:ada_personal))

    assert_response :success
    assert_select "p", /Personal accounts can't have other members/
    assert_select "form[action=?]", account_invitations_path(accounts(:ada_personal)), count: 0
  end
end
