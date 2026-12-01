# Preview all emails at http://localhost:3000/rails/mailers/account/invitation_mailer
class Account::InvitationMailerPreview < ActionMailer::Preview
  def invite
    account = Account.new(name: "Analytical Engine")
    inviter = Membership.new(account: account, user: User.new(email_address: "ada@example.com"),
      role: :owner
    )
    Account::InvitationMailer.invite(Account::Invitation.new(account: account, inviter: inviter,
      email_address: "grace@example.com", token: "preview-token"
    )
                                    )
  end
end
