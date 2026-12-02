class SessionsController < ApplicationController
  allow_unauthenticated_access only: :create
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_magic_link_path, alert: "Try again later."
  }

  def create
    if user = MagicLink.consume(params[:token])
      start_new_session_for user, remember: params[:remember] != "0"
      redirect_to after_authentication_url
    else
      redirect_to new_magic_link_path,
        alert: "That sign-in link has expired or was already used. Request a new one."
    end
  end

  def destroy
    terminate_session
    redirect_to new_magic_link_path, status: :see_other
  end
end
