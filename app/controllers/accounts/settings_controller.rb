class Accounts::SettingsController < ApplicationController
  include SettingsPage

  before_action :require_owner, :refuse_personal, only: :update

  def show
    account = Current.account
    render_settings "account",
      name: account.name,
      personal: account.personal?,
      purpose: helpers.purpose_props,
      update_path: (account_settings_path(account) if renamable?),
      leave_path: (account_departure_path(account) unless account.personal?),
      delete_path: (account_deletion_path(account) if renamable?),
      new_account_path: new_account_path
  end

  def update
    if Current.account.update(account_params)
      redirect_to account_settings_path(Current.account), notice: "Account renamed."
    else
      redirect_to account_settings_path(Current.account),
        inertia: { errors: Current.account.errors.to_hash(true) }
    end
  end

  private
  def renamable?
    Current.membership.owner? && !Current.account.personal?
  end

  def refuse_personal
    head :forbidden if Current.account.personal?
  end

  def account_params
    params.expect(account: [ :name ])
  end
end
