class Accounts::InvitationsController < ApplicationController
  include AccountScoped

  before_action :require_owner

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
