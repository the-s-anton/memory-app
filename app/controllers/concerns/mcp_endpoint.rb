# An MCP server over stateless Streamable HTTP. The bearer token's user decides which memberships
# the server reaches (`reachable_memberships`, set by the including controller); its scopes decide
# which tools are listed and callable.
module McpEndpoint
  extend ActiveSupport::Concern

  TOKEN_USE_PRECISION = 1.minute
  TOOLS = [
    Memories::SearchTool,
    Memories::FetchTool,
    Memories::IndexTool,
    Memories::SaveTool,
    Memories::ForgetTool,
    Skills::GetTool,
    Skills::SaveTool
  ].freeze
  # Tools under an earlier name: still callable, so existing connectors keep working, but never
  # listed, so they cost assistants nothing to load.
  RENAMED_TOOLS = [ Memories::CreateTool, Memories::GetTool ].freeze

  included do
    include Doorkeeper::Rails::Helpers

    # Assistants call from shared provider addresses, so the limit is per token, not per IP.
    rate_limit to: 120, within: 1.minute, only: :create,
      by: -> { Digest::SHA256.hexdigest(request.authorization.to_s) },
      with: -> { head :too_many_requests }
    before_action :authenticate_token, only: :create
  end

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
    @memberships = reachable_memberships.to_a if doorkeeper_token&.accessible?
    if @memberships.blank?
      challenge
    else
      user = User.find(doorkeeper_token.resource_owner_id)
      user.connect_assistant(doorkeeper_token.application.name)
      record_token_use
    end
  end

  # Settings shows when each assistant was last used; once a minute is precise enough and keeps
  # a busy assistant from writing on every call.
  def record_token_use
    last_used_at = doorkeeper_token.last_used_at
    if last_used_at.nil? || last_used_at < TOKEN_USE_PRECISION.ago
      doorkeeper_token.update_column(:last_used_at, Time.current)
    end
  end

  def challenge
    error = %(, error="invalid_token") if request.authorization.present?
    response.headers["WWW-Authenticate"] =
      %(Bearer resource_metadata="#{resource_metadata_url}") +
      %(, scope="#{Doorkeeper.config.scopes}"#{error})
    head :unauthorized
  end

  def server
    callable = (TOOLS + RENAMED_TOOLS).select do |tool|
      doorkeeper_token.includes_scope?(tool.required_scope)
    end
    listed = callable - RENAMED_TOOLS

    MCP::Server.new(
      name: Rails.configuration.x.product_name.parameterize,
      title: server_title,
      instructions: MemoryAssistantPrompt.text(@memberships),
      tools: callable,
      prompts: [ MemoryAssistantPrompt ],
      resources: readable? ? [ Memories::IndexResource ] : [],
      server_context: {
        memberships: @memberships,
        assistant: doorkeeper_token.application.name,
        url_options: {
          host: request.host,
          port: request.optional_port,
          protocol: request.protocol
        }
      }
    ).tap do |server|
      # The SDK asks with a tools/call's params too: only a call by name may reach a renamed tool.
      server.tools_list_handler { |params| params.to_h[:name] ? callable : listed }
    end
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
