# What an account is for, in a sentence: every assistant's instructions carry it, so saves land in
# the right account. The person sets their personal account's; owners set a shared account's.
class Accounts::PurposesController < ApplicationController
  include AccountScoped

  before_action :require_owner

  def update
    if Current.account.update(purpose_params)
      redirect_back_or_to account_settings_path(Current.account), notice: "Saved what it's for."
    else
      redirect_back_or_to account_settings_path(Current.account),
        inertia: { errors: Current.account.errors.to_hash(true) }
    end
  end

  private
  def purpose_params
    params.expect(account: [ :purpose ])
  end
end
