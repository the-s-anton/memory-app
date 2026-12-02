class Accounts::Settings::MembersController < ApplicationController
  include SettingsPage

  def show
    account = Current.account
    render_settings "members",
      account_name: account.name,
      personal: account.personal?,
      owner: owner?,
      members: account.memberships.includes(:user).order(:created_at).map { |member|
        member_props(member)
      },
      invitations: invitations.map { |invitation| invitation_props(invitation) },
      create_path: account_invitations_path(account),
      new_account_path: new_account_path,
      expires_in: helpers.distance_of_time_in_words(Account::Invitation::EXPIRES_IN)
  end

  private
  def owner?
    Current.membership.owner?
  end

  def invitations
    owner? ? Current.account.invitations.pending.order(:created_at) : Account::Invitation.none
  end

  def member_props(membership)
    {
      id: membership.id,
      email_address: membership.user.email_address,
      initials: membership.user.email_address.first(2).upcase,
      role: membership.owner? ? "Owner" : "Member",
      remove_path: (removable?(membership) ? account_membership_path(Current.account,
        membership
      ) : nil)
    }
  end

  # Owners remove other people; leaving oneself happens in the account section.
  def removable?(membership)
    owner? && membership != Current.membership
  end

  def invitation_props(invitation)
    {
      id: invitation.id,
      email_address: invitation.email_address,
      status: "Sent #{helpers.time_ago_in_words(invitation.sent_at)} ago, " \
        "expires in #{helpers.distance_of_time_in_words(Time.current, invitation.expires_at)}",
      resend_path: account_invitation_delivery_path(Current.account, invitation),
      withdraw_path: account_invitation_path(Current.account, invitation)
    }
  end
end
