# One account's MCP server over stateless Streamable HTTP. The bearer token's membership must
# belong to the account in the URL; its scopes decide which tools are listed and callable.
class Accounts::McpController < ActionController::API
  include Doorkeeper::Rails::Helpers

  TOOLS = [ Memories::IndexTool, Memories::GetTool, Memories::CreateTool ].freeze

  # Assistants call from shared provider addresses, so the limit is per token, not per IP.
  rate_limit to: 120, within: 1.minute, only: :create,
    by: -> { Digest::SHA256.hexdigest(request.authorization.to_s) },
    with: -> { head :too_many_requests }
  before_action :authenticate_token, only: :create

  def show
    head :method_not_allowed, allow: "POST"
  end

  def create
    reply = server.handle_json(request.raw_post, auth_info: auth_info)

    if reply
      render json: reply
    else
      head :accepted
    end
  end

  private
  def authenticate_token
    if doorkeeper_token&.accessible?
      @membership = Membership.find_by(id: doorkeeper_token.resource_owner_id,
        account_id: params[:account_id]
      )
    end
    challenge unless @membership
  end

  def challenge
    error = %(, error="invalid_token") if request.authorization.present?
    response.headers["WWW-Authenticate"] =
      %(Bearer resource_metadata="#{account_mcp_protected_resource_url(params[:account_id])}") +
      %(, scope="#{Doorkeeper.config.scopes}"#{error})
    head :unauthorized
  end

  def server
    MCP::Server.new(
      name: Rails.configuration.x.product_name.parameterize,
      title: "#{Rails.configuration.x.product_name}: #{@membership.account.name}",
      instructions: MemoryAssistantPrompt::TEXT,
      tools: TOOLS.select { |tool| doorkeeper_token.includes_scope?(tool.required_scope) },
      prompts: [ MemoryAssistantPrompt ],
      resources: readable? ? [ Memories::IndexResource ] : [],
      server_context: {
        membership: @membership,
        url_options: {
          host: request.host,
          port: request.optional_port,
          protocol: request.protocol
        }
      }
    )
  end

  def readable?
    doorkeeper_token.includes_scope?(Rails.configuration.x.oauth_scopes.fetch(:read))
  end

  def auth_info
    MCP::Server::OAuth::AccessToken.new(token: doorkeeper_token.id,
      client_id: doorkeeper_token.application.uid, scopes: doorkeeper_token.scopes.to_a,
      expires_at: doorkeeper_token.expires_at&.to_i
    )
  end
end
