class Accounts::InvitationsController < ApplicationController
  include AccountScoped

  before_action :require_owner, only: %i[ create destroy ]

  def index
    account = Current.account
    owner = Current.membership.owner?
    render inertia: "accounts/members", props: {
      account_name: account.name,
      personal: account.personal?,
      owner: owner,
      members: account.memberships.includes(:user).order(:created_at).map do |membership|
        {
          id: membership.id,
          email_address: membership.user.email_address,
          initials: membership.user.email_address.first(2).upcase,
          role: membership.owner? ? "Owner" : "Member",
          remove_path: (if owner && membership != Current.membership
                          account_membership_path(account,
                            membership
                          )
                        end)
        }
      end,
      invitations: (owner ? account.invitations.pending.order(:created_at) : []).map do |invitation|
        {
          id: invitation.id,
          email_address: invitation.email_address,
          status: "Sent #{helpers.time_ago_in_words(invitation.sent_at)} ago, " \
            "expires in #{helpers.distance_of_time_in_words(Time.current, invitation.expires_at)}",
          resend_path: account_invitation_delivery_path(account, invitation),
          withdraw_path: account_invitation_path(account, invitation)
        }
      end,
      create_path: account_invitations_path(account),
      new_account_path: new_account_path,
      expires_in: helpers.distance_of_time_in_words(Account::Invitation::EXPIRES_IN)
    }
  end

  def create
    invitation = Current.account.invitations.build(inviter: Current.membership, **invitation_params)

    if invitation.save
      redirect_to account_invitations_path(Current.account),
        notice: "Invitation sent to #{invitation.email_address}."
    else
      redirect_to account_invitations_path(Current.account),
        inertia: { errors: invitation.errors.to_hash(true) }
    end
  end

  def destroy
    Current.account.invitations.find(params[:id]).destroy!
    redirect_to account_invitations_path(Current.account), notice: "Invitation withdrawn."
  end

  private
  def invitation_params
    params.expect(account_invitation: [ :email_address ])
  end
end
