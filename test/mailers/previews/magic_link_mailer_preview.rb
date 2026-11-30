# Preview all emails at http://localhost:3000/rails/mailers/magic_link_mailer
class MagicLinkMailerPreview < ActionMailer::Preview
  def sign_in
    MagicLinkMailer.sign_in(MagicLink.new(email_address: "ada@example.com", token: "preview-token"))
  end
end
