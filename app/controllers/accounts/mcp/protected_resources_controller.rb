# Protected resource metadata (RFC 9728) for one account's MCP URL.
class Accounts::Mcp::ProtectedResourcesController < ActionController::API
  def show
    account = Account.find(params[:account_id])

    render json: {
      resource: account_mcp_url(account),
      authorization_servers: [ root_url.chomp("/") ],
      scopes_supported: Doorkeeper.config.scopes.to_a,
      bearer_methods_supported: %w[ header ]
    }
  end
end
