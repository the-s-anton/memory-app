class Accounts::Settings::DataController < ApplicationController
  include SettingsPage

  def show
    render_settings "data", download_path: account_download_path(Current.account)
  end
end
