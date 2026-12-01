# Tokens and JSON-RPC calls for MCP endpoint tests.
module McpTestHelper
  # A user's token reaches every account they belong to, as a connector made from the
  # person-wide MCP URL; a membership's token is bound to that one account, as a connector made
  # from the account's own URL.
  def connector_token(owner, scopes: "memory:read memory:write")
    application = OAuth::Application.create!(name: "Claude", redirect_uri: "https://claude.ai/api/mcp/auth_callback",
      confidential: false
    )
    binding = if owner.is_a?(Membership)
      { resource_owner_id: owner.user_id, account_id: owner.account_id }
    else
      { resource_owner_id: owner.id }
    end
    Doorkeeper::AccessToken.create!(application: application, scopes: scopes, expires_in: 2.hours,
      **binding
    ).plaintext_token
  end

  # `account` nil calls the person-wide endpoint.
  def mcp_call(account, token, method, params = {})
    post account ? account_mcp_path(account) : mcp_path,
      params: { jsonrpc: "2.0", id: 1, method: method, params: params }.to_json,
      headers: {
        "Authorization" => "Bearer #{token}",
        "Content-Type" => "application/json",
        "Accept" => "application/json, text/event-stream"
      }
    response.parsed_body
  end

  def call_tool(account, token, name, arguments = {})
    mcp_call(account, token, "tools/call", { name: name, arguments: arguments })
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include McpTestHelper
end
