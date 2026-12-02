class Accounts::Settings::ConnectionsController < ApplicationController
  include AccountScoped

  before_action :set_application

  def update
    if Current.user.choose_accounts(@application, params[:account_ids])
      reached = Current.user.memberships_reached_by(@application).alphabetically.map(&:account)
      redirect_to account_settings_assistants_path(Current.account),
        notice: "#{@application.name} now reaches #{reached.map(&:name).to_sentence}."
    else
      redirect_to account_settings_assistants_path(Current.account),
        alert: "Choose at least one account for #{@application.name} to reach."
    end
  end

  def destroy
    Current.user.disconnect(@application)
    redirect_to account_settings_assistants_path(Current.account),
      notice: "#{@application.name} was disconnected."
  end

  private
  def set_application
    @application = Current.user.connected_applications.find(params[:id])
  end
end
