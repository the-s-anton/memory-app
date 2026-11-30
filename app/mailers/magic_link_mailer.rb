class MagicLinkMailer < ApplicationMailer
  def sign_in(magic_link)
    @magic_link = magic_link
    mail to: magic_link.email_address,
      subject: "Your #{Rails.configuration.x.product_name} sign-in link"
  end
end
