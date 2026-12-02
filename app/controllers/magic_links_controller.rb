class MagicLinksController < ApplicationController
  # Sign-in emails one address may get an hour, whoever asks, so nobody can flood an inbox.
  ADDRESS_LIMIT = 5

  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_to new_magic_link_path, alert: "Try again later."
  }
  rate_limit to: ADDRESS_LIMIT, within: 1.hour, only: :create, name: "address",
    by: -> {
      MagicLink.normalize_value_for(:email_address, magic_link_params[:email_address].to_s)
    },
    with: -> { redirect_to new_magic_link_path, alert: "Try again later." }
  before_action :redirect_signed_in_user, only: %i[ new show ]

  def new
    @magic_link = MagicLink.new
  end

  def create
    @magic_link = MagicLink.new(magic_link_params)

    if @magic_link.save
      MagicLinkMailer.sign_in(@magic_link).deliver_later
      redirect_to new_magic_link_path,
        notice: "Check your email for a sign-in link sent to #{@magic_link.email_address}."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @magic_link = MagicLink.active.find_by(token: params[:token])
    unless @magic_link
      redirect_to new_magic_link_path,
        alert: "That sign-in link has expired or was already used. Request a new one."
    end
  end

  private
  def redirect_signed_in_user
    redirect_to root_path if authenticated?
  end

  def magic_link_params
    params.expect(magic_link: [ :email_address ])
  end
end
