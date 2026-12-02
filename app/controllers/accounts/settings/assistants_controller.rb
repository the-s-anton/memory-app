class Accounts::Settings::AssistantsController < ApplicationController
  include SettingsPage

  def show
    render_settings "assistants", helpers.setup_props(Current.account)
  end
end
