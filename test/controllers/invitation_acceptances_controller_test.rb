require "test_helper"

class InvitationAcceptancesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @invitation = account_invitations(:grace_to_analytical_engine)
  end

  test "the link shows which account the invitation is for" do
    get invitation_acceptance_path(token: @invitation.token)

    assert_response :success
    assert_select "h1", "Join Analytical Engine"
    assert_select "p", /grace@example\.com/
    assert_select "form[action=?] input[name=token][value=?]", invitation_acceptance_path,
      @invitation.token
  end

  test "accepting signs a new invitee up and opens the account" do
    invitation = accounts(:analytical_engine).invitations.create!(
      inviter: memberships(:ada_analytical_engine), email_address: "new@example.com"
    )

    post invitation_acceptance_path, params: { token: invitation.token }

    assert_redirected_to account_root_path(accounts(:analytical_engine))
    assert cookies[:session_id]
    follow_redirect!
    assert_response :success
    assert_select "h1", "Analytical Engine"
  end

  test "an existing person signs in first: the invitation link never opens their accounts" do
    post invitation_acceptance_path, params: { token: @invitation.token }

    assert_redirected_to new_magic_link_path
    assert_equal "Sign in as grace@example.com to join Analytical Engine.", flash[:notice]
    assert_nil cookies[:session_id]
    assert_nil @invitation.reload.accepted_at
  end

  test "the invitee already signed in accepts without a new sign-in" do
    sign_in_as users(:grace)

    post invitation_acceptance_path, params: { token: @invitation.token }

    assert_redirected_to account_root_path(accounts(:analytical_engine))
    assert users(:grace).memberships.exists?(account: accounts(:analytical_engine))
  end

  test "someone else signed in can't accept another person's invitation" do
    @account = accounts(:analytical_engine)
    sign_in_as users(:ada)

    get invitation_acceptance_path(token: @invitation.token)
    assert_select "p", /sent to grace@example\.com/
    assert_select "form[action=?]", invitation_acceptance_path, count: 0

    post invitation_acceptance_path, params: { token: @invitation.token }
    assert_response :forbidden
    assert_nil @invitation.reload.accepted_at
  end

  test "a used or expired link is refused" do
    @invitation.update!(accepted_at: Time.current)

    get invitation_acceptance_path(token: @invitation.token)
    assert_redirected_to new_magic_link_path
    assert_equal "That invitation has expired or was already used. Ask for a new one.",
      flash[:alert]

    post invitation_acceptance_path, params: { token: @invitation.token }
    assert_redirected_to new_magic_link_path
    assert_nil cookies[:session_id]
  end
end
