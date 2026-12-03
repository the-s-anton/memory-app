require "test_helper"

class Account::InvitationMailerTest < ActionMailer::TestCase
  test "invite sends the one-time link to the invited address" do
    invitation = account_invitations(:grace_to_analytical_engine)

    mail = Account::InvitationMailer.invite(invitation)

    assert_equal [ "grace@example.com" ], mail.to
    assert_equal "Join Analytical Engine on #{Rails.configuration.x.product_name}", mail.subject
    link = Rails.application.routes.url_helpers.invitation_acceptance_path(token: invitation.token)
    assert_includes mail.text_part.body.to_s, link
    assert_includes mail.html_part.body.to_s, link
  end
end
