# One account's MCP server. Only tokens issued for this account's URL are accepted, and only
# while their user still belongs to the account.
class Accounts::McpController < ActionController::API
  include McpEndpoint

  private
  def reachable_memberships
    Membership.active.includes(:account).where(user_id: doorkeeper_token.resource_owner_id,
      account_id: doorkeeper_token.account_id
    ).where(account_id: params[:account_id])
  end

  def resource_metadata_url
    account_mcp_protected_resource_url(params[:account_id])
  end

  def server_title
    "#{Rails.configuration.x.product_name}: #{@memberships.sole.account.name}"
  end
end
