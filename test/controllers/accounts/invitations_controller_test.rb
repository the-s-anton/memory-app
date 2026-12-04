require "test_helper"

class Accounts::InvitationsControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @account = accounts(:analytical_engine)
  end

  test "an owner sees members and pending invitations" do
    sign_in_as users(:ada)

    get account_settings_members_path(@account)

    assert_response :success
    assert_inertia_component "accounts/settings/members"
    assert_inertia_props owner: true, create_path: account_invitations_path(@account)
    assert_includes members, [ "ada@example.com", "Owner" ]
    assert_equal [ "grace@example.com" ], inertia.props[:invitations].map { |invitation|
      invitation[:email_address]
    }
  end

  test "an owner invites by email" do
    sign_in_as users(:ada)

    assert_enqueued_emails 1 do
      post account_invitations_path(@account),
        params: { account_invitation: { email_address: "new@example.com" } }
    end

    assert_redirected_to account_settings_members_path(@account)
    assert @account.invitations.exists?(email_address: "new@example.com",
      inviter: memberships(:ada_analytical_engine)
    )
  end

  test "one person sends a limited number of invitations an hour, across all their accounts" do
    sign_in_as users(:ada)
    Accounts::InvitationsController::HOURLY_LIMIT.times do |number|
      post account_invitations_path(@account),
        params: { account_invitation: { email_address: "invitee#{number}@example.com" } }
    end

    assert_no_enqueued_emails do
      post account_invitations_path(@account),
        params: { account_invitation: { email_address: "one-more@example.com" } }
    end
    assert_redirected_to account_settings_members_path(@account)
    assert_not @account.invitations.exists?(email_address: "one-more@example.com")
  end

  test "an invalid invitation is shown with its error" do
    sign_in_as users(:ada)

    post account_invitations_path(@account),
      params: { account_invitation: { email_address: "ada@example.com" } }

    assert_redirected_to account_settings_members_path(@account)
    follow_redirect!
    assert_match "already belongs to a member", inertia.props[:errors][:email_address].sole
  end

  test "an owner withdraws a pending invitation" do
    sign_in_as users(:ada)

    delete account_invitation_path(@account, account_invitations(:grace_to_analytical_engine))

    assert_redirected_to account_settings_members_path(@account)
    assert_not Account::Invitation.exists?(account_invitations(:grace_to_analytical_engine).id)
  end

  test "a member sees who belongs but can't invite" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)

    get account_settings_members_path(@account)
    assert_response :success
    assert_equal 2, members.size
    assert_inertia_props owner: false, invitations: []

    post account_invitations_path(@account),
      params: { account_invitation: { email_address: "new@example.com" } }
    assert_response :forbidden

    delete account_invitation_path(@account, account_invitations(:grace_to_analytical_engine))
    assert_response :forbidden
  end

  test "a personal account offers a shared account for inviting people" do
    sign_in_as users(:ada)

    get account_settings_members_path(accounts(:ada_personal))

    assert_response :success
    assert_inertia_props personal: true, new_account_path: new_account_path
  end

  test "pending invitations say when they were sent and when they expire" do
    sign_in_as users(:ada)
    account_invitations(:grace_to_analytical_engine).update_columns(sent_at: 2.days.ago)

    get account_settings_members_path(@account)

    invitation = inertia.props[:invitations].sole
    assert_equal "Sent 2 days ago, expires in 5 days", invitation[:status]
    assert_equal account_invitation_delivery_path(@account,
      account_invitations(:grace_to_analytical_engine)
    ), invitation[:resend_path]
  end

  test "an owner sends a pending invitation again" do
    sign_in_as users(:ada)

    assert_enqueued_emails 1 do
      post account_invitation_delivery_path(@account,
        account_invitations(:grace_to_analytical_engine)
      )
    end

    assert_redirected_to account_settings_members_path(@account)
    assert_equal "Invitation sent to grace@example.com again.", flash[:notice]
  end

  test "an invitation goes out again at most a few times an hour, from any address" do
    sign_in_as users(:ada)
    invitation = account_invitations(:grace_to_analytical_engine)
    User::EmailAddress::LINKS_PER_HOUR.times do |attempt|
      post account_invitation_delivery_path(@account, invitation),
        env: { "REMOTE_ADDR" => "203.0.113.#{attempt}" }
    end

    assert_no_enqueued_emails do
      post account_invitation_delivery_path(@account, invitation),
        env: { "REMOTE_ADDR" => "198.51.100.7" }
    end
  end

  test "a member can't send an invitation again" do
    @account.memberships.create!(user: users(:grace), role: :member)
    sign_in_as users(:grace)

    assert_no_enqueued_emails do
      post account_invitation_delivery_path(@account,
        account_invitations(:grace_to_analytical_engine)
      )
    end
    assert_response :forbidden
  end

  private
  def members
    inertia.props[:members].map { |member| member.values_at(:email_address, :role) }
  end
end
