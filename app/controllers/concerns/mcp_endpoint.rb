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

  included do
    include Doorkeeper::Rails::Helpers

    # Assistants call from shared provider addresses, so the limit is per token; requests
    # without one (discovery, the first unauthorized call) are limited per address instead.
    rate_limit to: 120, within: 1.minute, only: :create,
      by: -> {
        if request.authorization.present?
          Digest::SHA256.hexdigest(request.authorization)
        else
          request.remote_ip
        end
      },
      with: -> { head :too_many_requests }
    before_action :authenticate_token, only: :create
  end

  def show
    head :method_not_allowed, allow: "POST"
  end

  def create
    return refuse_batch if batch?

    reply = server.handle_json(request.raw_post, auth_info: auth_info)

    if reply
      render json: reply
    else
      head :accepted
    end
  end

  private
  # The rate limit counts HTTP requests, so a JSON-RPC batch (dropped from MCP in 2025-06-18)
  # would run any number of calls for the price of one.
  def batch?
    request.raw_post.lstrip.start_with?("[")
  end

  def refuse_batch
    render status: :bad_request, json: {
      jsonrpc: "2.0", id: nil, error: { code: -32600, message: "Batch requests are not supported" }
    }
  end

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
    tools = TOOLS.select { |tool| doorkeeper_token.includes_scope?(tool.required_scope) }

    MCP::Server.new(
      name: Rails.configuration.x.product_name.parameterize,
      title: server_title,
      # The brand mark and site, which clients show beside the connector (protocol 2025-11-25).
      website_url: root_url,
      icons: [
        {
          src: helpers.vite_asset_url("images/icon.png"),
          mime_type: "image/png",
          sizes: [ "512x512" ]
        },
        {
          src: helpers.vite_asset_url("images/icon.svg"),
          mime_type: "image/svg+xml",
          sizes: [ "any" ]
        }
      ],
      instructions: MemoryAssistantPrompt.text(@memberships, readable: readable?),
      tools: tools,
      prompts: [ MemoryAssistantPrompt ],
      resources: readable? ? [ Memories::IndexResource ] : [],
      server_context: {
        memberships: @memberships,
        readable: readable?,
        assistant: doorkeeper_token.application.name,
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
