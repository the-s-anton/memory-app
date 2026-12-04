class HomeController < ApplicationController
  include SitePage

  def index
    if authenticated?
      redirect_to account_root_path(Current.user.personal_account)
    elsif !site_request?
      redirect_to new_session_path
    end
  end
end
