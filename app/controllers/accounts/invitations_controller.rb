class Accounts::InvitationsController < ApplicationController
  include AccountScoped

  before_action :require_owner, only: %i[ create destroy ]

  def index
    @memberships = Current.account.memberships.includes(:user).order(:created_at)
    if Current.membership.owner?
      @invitations = Current.account.invitations.pending.order(:created_at)
    end
    @invitation ||= Current.account.invitations.build
  end

  def create
    @invitation = Current.account.invitations.build(inviter: Current.membership,
      **invitation_params
    )

    if @invitation.save
      redirect_to account_invitations_path(Current.account),
        notice: "Invitation sent to #{@invitation.email_address}."
    else
      index
      render :index, status: :unprocessable_entity
    end
  end

  def destroy
    Current.account.invitations.find(params[:id]).destroy!
    redirect_to account_invitations_path(Current.account), notice: "Invitation withdrawn."
  end

  private
  def require_owner
    head :forbidden unless Current.membership.owner?
  end

  def invitation_params
    params.expect(account_invitation: [ :email_address ])
  end
end
