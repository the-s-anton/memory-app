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

  test "a forwarded link signs no one in: a new invitee proves the address by sign-in link" do
    invitation = accounts(:analytical_engine).invitations.create!(
      inviter: memberships(:ada_analytical_engine), email_address: "new@example.com"
    )

    post invitation_acceptance_path, params: { token: invitation.token }

    assert_redirected_to new_session_path
    assert_equal "Sign in as new@example.com to join Analytical Engine.", flash[:notice]
    assert_nil cookies[:session_id]
    assert_not User.exists?(email_address: "new@example.com")
    assert_nil invitation.reload.accepted_at
  end

  test "a new invitee signs up by sign-in link, then joins" do
    invitation = accounts(:analytical_engine).invitations.create!(
      inviter: memberships(:ada_analytical_engine), email_address: "new@example.com"
    )
    post invitation_acceptance_path, params: { token: invitation.token }

    post session_path, params: { magic_link: { email_address: "new@example.com" } }
    post session_magic_link_path,
      params: { token: MagicLink.find_by!(email_address: "new@example.com").token }
    assert_redirected_to invitation_acceptance_url(token: invitation.token)

    post invitation_acceptance_path, params: { token: invitation.token }
    assert_redirected_to account_root_path(accounts(:analytical_engine))
    follow_redirect!
    assert_equal "Analytical Engine", inertia.props[:shell][:account][:name]
    assert User.find_by!(email_address: "new@example.com").memberships
      .find_by!(account: accounts(:analytical_engine)).member?
  end

  test "an existing person signs in first: the invitation link never opens their accounts" do
    post invitation_acceptance_path, params: { token: @invitation.token }

    assert_redirected_to new_session_path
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
    assert_select "form[action=?] input[name=?][value=?]", email_addresses_path,
      "email_address[email_address]", "grace@example.com"

    post invitation_acceptance_path, params: { token: @invitation.token }
    assert_response :forbidden
    assert_nil @invitation.reload.accepted_at
  end

  test "a used or expired link is refused" do
    @invitation.update!(accepted_at: Time.current)

    get invitation_acceptance_path(token: @invitation.token)
    assert_redirected_to new_session_path
    assert_equal "That invitation has expired or was already used. Ask for a new one.",
      flash[:alert]

    post invitation_acceptance_path, params: { token: @invitation.token }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end
end
