class Accounts::Invitations::DeliveriesController < ApplicationController
  include AccountScoped

  rate_limit to: 10, within: 10.minutes, with: -> {
    redirect_to account_settings_members_path(Current.account), alert: "Try again later."
  }

  before_action :require_owner

  def create
    invitation = Current.account.invitations.pending.find(params[:invitation_id])
    invitation.resend
    redirect_to account_settings_members_path(Current.account),
      notice: "Invitation sent to #{invitation.email_address} again."
  end
end
