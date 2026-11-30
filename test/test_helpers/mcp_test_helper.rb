# Tokens and JSON-RPC calls for MCP endpoint tests.
module McpTestHelper
  def connector_token(membership, scopes: "memory:read memory:write")
    application = OAuth::Application.create!(name: "Claude", redirect_uri: "https://claude.ai/api/mcp/auth_callback",
      confidential: false
    )
    Doorkeeper::AccessToken.create!(application: application, resource_owner_id: membership.id,
      scopes: scopes, expires_in: 2.hours
    ).plaintext_token
  end

  def mcp_call(account, token, method, params = {})
    post account_mcp_path(account),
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
