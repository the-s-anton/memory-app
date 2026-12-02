class Accounts::Settings::ProfilesController < ApplicationController
  include SettingsPage

  def show
    render_settings "profile", email_address: Current.user.email_address
  end
end
