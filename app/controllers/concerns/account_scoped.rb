module AccountScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_current_membership
  end

  private
  def set_current_membership
    Current.membership = Current.user.memberships.find_by!(account_id: params[:account_id])
  end

  def require_owner
    head :forbidden unless Current.membership.owner?
  end
end
