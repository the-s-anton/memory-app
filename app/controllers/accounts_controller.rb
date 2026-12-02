class AccountsController < ApplicationController
  def new
    render inertia: "accounts/new", props: { create_path: accounts_path }
  end

  def create
    account = Current.user.build_owned_account(account_params)

    if account.save
      redirect_to account_settings_members_path(account)
    else
      redirect_to new_account_path, inertia: { errors: account.errors.to_hash(true) }
    end
  end

  private
  def account_params
    params.expect(account: [ :name ])
  end
end
