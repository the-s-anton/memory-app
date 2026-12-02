# Preview all emails at http://localhost:3000/rails/mailers/user/email_verification_mailer
class User::EmailVerificationMailerPreview < ActionMailer::Preview
  def verify
    User::EmailVerificationMailer.verify(User::EmailVerification.new(
      user: User.new(email_address: "ada@example.com"), email_address: "ada@engines.example",
      token: "preview-token"
    )
                                        )
  end
end
