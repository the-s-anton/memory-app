# Protected resource metadata (RFC 9728) for the person-wide MCP URL.
class Mcp::ProtectedResourcesController < ActionController::API
  def show
    render json: {
      resource: mcp_url,
      authorization_servers: [ root_url.chomp("/") ],
      scopes_supported: Doorkeeper.config.scopes.to_a,
      bearer_methods_supported: %w[ header ]
    }
  end
end
