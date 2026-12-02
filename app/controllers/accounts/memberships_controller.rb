class Accounts::MembershipsController < ApplicationController
  include AccountScoped

  before_action :require_owner
  before_action :set_membership

  def destroy
    if @membership.remove
      redirect_to account_settings_members_path(Current.account),
        notice: "#{@membership.user.email_address} was removed."
    else
      redirect_to account_settings_members_path(Current.account),
        alert: @membership.errors.full_messages.to_sentence
    end
  end

  private
  # Leaving one's own account is not this page's job; owners remove other people.
  def set_membership
    @membership = Current.account.memberships.find(params[:id])
    head :forbidden if @membership == Current.membership
  end
end
