class InvitationAcceptancesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_magic_link_path, alert: "Try again later."
  }

  before_action :set_invitation
  before_action :require_invitee_to_sign_in, :refuse_someone_else, only: :create

  def show
  end

  def create
    if Account::Invitation.accept(@invitation.token, Current.user)
      redirect_to account_root_path(@invitation.account)
    else
      redirect_expired
    end
  end

  private
  def set_invitation
    @invitation = Account::Invitation.pending.find_by(token: params[:token])
    redirect_expired unless @invitation
  end

  def redirect_expired
    redirect_to new_magic_link_path,
      alert: "That invitation has expired or was already used. Ask for a new one."
  end

  def refuse_someone_else
    head :forbidden unless @invitation.for?(Current.user)
  end

  # Signing in (or up) by magic link proves the address; a forwarded invitation can't.
  def require_invitee_to_sign_in
    unless authenticated?
      session[:return_to_after_authenticating] = invitation_acceptance_url(token: @invitation.token)
      redirect_to new_magic_link_path,
        notice: "Sign in as #{@invitation.email_address} to join #{@invitation.account.name}."
    end
  end
end
