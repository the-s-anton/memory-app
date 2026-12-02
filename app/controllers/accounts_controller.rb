class AccountsController < ApplicationController
  # Every account adds nightly upkeep with model calls; nobody needs dozens a day.
  rate_limit to: 10, within: 1.day, only: :create, by: -> { Current.user.id },
    with: -> { redirect_to new_account_path, alert: "That's enough new accounts for today." }

  def new
    render inertia: "accounts/new", props: {
      create_path: accounts_path, purpose_limit: Account::PURPOSE_LENGTH_LIMIT
    }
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
    params.expect(account: [ :name, :purpose ])
  end
end
