require "test_helper"

class OAuth::DiscoveryTest < ActionDispatch::IntegrationTest
  test "authorization metadata advertises PKCE S256 and registration, not metadata documents" do
    get oauth_authorization_server_path

    assert_response :success
    body = response.parsed_body
    assert_equal root_url.chomp("/"), body["issuer"]
    assert_equal [ oauth_authorization_url, oauth_token_url, oauth_registrations_url ],
      body.values_at("authorization_endpoint", "token_endpoint", "registration_endpoint")
    assert_equal [ "S256" ], body["code_challenge_methods_supported"]
    assert_equal %w[ memory:read memory:write ], body["scopes_supported"]
    # Claude prefers metadata documents when advertised, and claude.ai answers 403 to Fly's
    # addresses; registration works from anywhere.
    assert_nil body["client_id_metadata_document_supported"]
  end

  test "each account's MCP URL has its own protected resource metadata" do
    account = accounts(:analytical_engine)

    get account_mcp_protected_resource_path(account)

    assert_response :success
    assert_equal account_mcp_url(account), response.parsed_body["resource"]
    assert_equal [ root_url.chomp("/") ], response.parsed_body["authorization_servers"]
  end

  test "the person-wide MCP URL has its own protected resource metadata" do
    get mcp_protected_resource_path

    assert_response :success
    assert_equal mcp_url, response.parsed_body["resource"]
  end
end
