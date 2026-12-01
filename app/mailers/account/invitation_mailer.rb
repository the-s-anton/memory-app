class Account::InvitationMailer < ApplicationMailer
  def invite(invitation)
    @invitation = invitation
    mail to: invitation.email_address,
      subject: "Join #{invitation.account.name} on #{Rails.configuration.x.product_name}"
  end
end
