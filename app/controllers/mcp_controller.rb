# The person-wide MCP server: one connector reaches the accounts its user chose for it, or all of
# them (User#memberships_reached_by).
# Only tokens issued for this URL (no bound account) are accepted here.
class McpController < ActionController::API
  include McpEndpoint

  private
  def reachable_memberships
    if doorkeeper_token.account_id.nil?
      User.find(doorkeeper_token.resource_owner_id)
        .memberships_reached_by(doorkeeper_token.application).alphabetically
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
