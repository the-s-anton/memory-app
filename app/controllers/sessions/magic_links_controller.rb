# The emailed sign-in link. Opening it (show) only asks to continue, so mail scanners that follow
# links can't use it up; continuing (create) consumes it and signs in.
class Sessions::MagicLinksController < ApplicationController
  EXPIRED = "That sign-in link has expired or was already used. Request a new one."

  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_session_path, alert: "Try again later."
  }
  before_action :redirect_signed_in_user, only: :show

  def show
    @magic_link = MagicLink.active.find_by(token: params[:token])
    redirect_to new_session_path, alert: EXPIRED unless @magic_link
  end

  def create
    email_address = MagicLink.active.find_by(token: params[:token])&.email_address
    if user = MagicLink.consume(params[:token])
      start_new_session_for user, email_address:, remember: params[:remember] != "0"
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: EXPIRED
    end
  end

  private
  def redirect_signed_in_user
    redirect_to root_path if authenticated?
  end
end
