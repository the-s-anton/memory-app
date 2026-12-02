# Sign-in starts here: the email form (new) sends a one-time link (create); the link opens
# Sessions::MagicLinksController, which starts the session. Signing out ends it (destroy).
class SessionsController < ApplicationController
  # Sign-in emails one address may get an hour, whoever asks, so nobody can flood an inbox.
  ADDRESS_LIMIT = 5

  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_session_path, alert: "Try again later."
  }
  rate_limit to: ADDRESS_LIMIT, within: 1.hour, only: :create, name: "address",
    by: -> {
      MagicLink.normalize_value_for(:email_address, magic_link_params[:email_address].to_s)
    },
    with: -> { redirect_to new_session_path, alert: "Try again later." }
  before_action :redirect_signed_in_user, only: :new

  def new
    @magic_link = MagicLink.new
  end

  def create
    @magic_link = MagicLink.new(magic_link_params)

    if @magic_link.save
      MagicLinkMailer.sign_in(@magic_link).deliver_later
      redirect_to new_session_path, flash: { sent_to: @magic_link.email_address }
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end

  private
  def redirect_signed_in_user
    redirect_to root_path if authenticated?
  end

  def magic_link_params
    params.expect(magic_link: [ :email_address ])
  end
end
