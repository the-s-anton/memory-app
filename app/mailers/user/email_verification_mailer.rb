class User::EmailVerificationMailer < ApplicationMailer
  def verify(verification)
    @verification = verification
    mail to: verification.email_address,
      subject: "Confirm your email address for #{Rails.configuration.x.product_name}"
  end
end
