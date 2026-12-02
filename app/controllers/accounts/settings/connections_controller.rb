class Accounts::Settings::ConnectionsController < ApplicationController
  include AccountScoped

  def destroy
    application = Current.user.connected_applications.find(params[:id])
    Current.user.disconnect(application)
    redirect_to account_settings_assistants_path(Current.account),
      notice: "#{application.name} was disconnected."
  end
end
