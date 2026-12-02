class Accounts::InvitationsController < ApplicationController
  include AccountScoped

  # Each invitation emails an address the owner names: a cap per person keeps our sender
  # domain from being used for bulk mail.
  HOURLY_LIMIT = 30

  before_action :require_owner
  rate_limit to: HOURLY_LIMIT, within: 1.hour, only: :create, by: -> { Current.user.id },
    with: -> {
      redirect_to account_settings_members_path(Current.account),
        alert: "That's a lot of invitations at once. Try again in an hour."
    }

  def create
    invitation = Current.account.invitations.build(inviter: Current.membership, **invitation_params)

    if invitation.save
      redirect_to account_settings_members_path(Current.account),
        notice: "Invitation sent to #{invitation.email_address}."
    else
      redirect_to account_settings_members_path(Current.account),
        inertia: { errors: invitation.errors.to_hash(true) }
    end
  end

  def destroy
    Current.account.invitations.find(params[:id]).destroy!
    redirect_to account_settings_members_path(Current.account), notice: "Invitation withdrawn."
  end

  private
  def invitation_params
    params.expect(account_invitation: [ :email_address ])
  end
end
