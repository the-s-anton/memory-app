class HomeController < ApplicationController
  allow_unauthenticated_access

  def index
    redirect_to account_root_path(Current.user.personal_account) if authenticated?
  end
end
