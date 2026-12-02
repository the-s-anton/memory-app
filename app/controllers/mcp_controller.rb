# The person-wide MCP server: one connector reaches every account the token's user belongs to.
# Only tokens issued for this URL (no bound account) are accepted here.
class McpController < ActionController::API
  include McpEndpoint

  private
  def reachable_memberships
    if doorkeeper_token.account_id.nil?
      Membership.active.alphabetically.where(user_id: doorkeeper_token.resource_owner_id)
    else
      Membership.none
    end
  end

  def resource_metadata_url
    mcp_protected_resource_url
  end

  def server_title
    Rails.configuration.x.product_name
  end
end
