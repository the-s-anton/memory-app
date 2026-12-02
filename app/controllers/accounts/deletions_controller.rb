class Accounts::DeletionsController < ApplicationController
  include AccountScoped

  before_action :require_owner, :refuse_personal

  def create
    account = Current.account

    if params[:confirmation] == account.name
      account.purge_later
      redirect_to account_root_path(Current.user.personal_account),
        notice: "#{account.name} was deleted."
    else
      redirect_to account_settings_path(account),
        inertia: { errors: { confirmation: [ "Type #{account.name} to confirm" ] } }
    end
  end

  private
  def refuse_personal
    head :forbidden if Current.account.personal?
  end
end
