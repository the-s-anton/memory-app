require "test_helper"

class User::EmailVerificationMailerTest < ActionMailer::TestCase
  test "the link goes to the address being added and names who asked for it" do
    verification = user_email_verifications(:ada_work)

    mail = User::EmailVerificationMailer.verify(verification)

    assert_equal [ "ada@engines.example" ], mail.to
    link = Rails.application.routes.url_helpers.email_address_verification_path(
      token: verification.token
    )
    assert_includes mail.text_part.body.to_s, link
    assert_includes mail.html_part.body.to_s, link
    assert_includes mail.text_part.body.to_s, "ada@example.com asked to add this address"
  end
end
