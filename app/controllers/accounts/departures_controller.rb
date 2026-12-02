class Accounts::DeparturesController < ApplicationController
  include AccountScoped

  def create
    membership = Current.membership

    if membership.account.personal?
      head :forbidden
    elsif membership.remove
      redirect_to account_root_path(Current.user.personal_account),
        notice: "You left #{membership.account.name}."
    else
      redirect_to account_settings_path(membership.account),
        alert: membership.errors.full_messages.to_sentence
    end
  end
end
