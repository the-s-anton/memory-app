class InvitationAcceptancesController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_magic_link_path, alert: "Try again later."
  }

  before_action :set_invitation
  before_action :refuse_someone_else, :require_existing_invitee_to_sign_in, only: :create

  def show
  end

  def create
    if user = Account::Invitation.accept(@invitation.token)
      start_new_session_for user unless authenticated?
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
    head :forbidden if authenticated? && !@invitation.for?(Current.user)
  end

  # The link lives for days, unlike a sign-in link, so it only ever signs up a new person.
  def require_existing_invitee_to_sign_in
    if !authenticated? && User.exists?(email_address: @invitation.email_address)
      session[:return_to_after_authenticating] = invitation_acceptance_url(token: @invitation.token)
      redirect_to new_magic_link_path,
        notice: "Sign in as #{@invitation.email_address} to join #{@invitation.account.name}."
    end
  end
end
