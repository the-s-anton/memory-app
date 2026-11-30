class AccountsController < ApplicationController
  def new
    @account = Account.new
  end

  def create
    @account = Current.user.build_owned_account(account_params)

    if @account.save
      redirect_to account_root_path(@account)
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
  def account_params
    params.expect(account: [ :name ])
  end
end
