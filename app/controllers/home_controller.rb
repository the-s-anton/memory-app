class HomeController < ApplicationController
  # The hero's scenes; the first is the default and ?scene= previews another.
  SCENES = %w[valley galaxy library].freeze

  allow_unauthenticated_access

  def index
    if authenticated?
      redirect_to account_root_path(Current.user.personal_account)
    elsif !site_request?
      redirect_to new_session_path
    else
      @scene = params[:scene].presence_in(SCENES) || SCENES.first
      render layout: "site"
    end
  end

  private
  # On its own host, the home page links into the app's host.
  def default_url_options
    Rails.configuration.x.site_host ? Rails.configuration.action_mailer.default_url_options : super
  end

  def site_request?
    Rails.configuration.x.site_host.in?([ nil, request.host ])
  end
end
