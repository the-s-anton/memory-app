require "test_helper"

# A connector's whole journey: register, consent for one account, exchange the code with PKCE,
# then call that account's MCP server.
class McpConnectionTest < ActionDispatch::IntegrationTest
  REDIRECT_URI = "https://claude.ai/api/mcp/auth_callback"

  setup do
    @user = users(:ada)
    @account = accounts(:analytical_engine)
    @verifier = SecureRandom.urlsafe_base64(48)
    @challenge = Base64.urlsafe_encode64(Digest::SHA256.digest(@verifier), padding: false)
  end

  test "a registered client connects to the account named in resource" do
    client_id = register_client
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id))
    assert_response :success
    assert_select "h1", "Connect Claude to Analytical Engine"
    assert_select "code", "claude.ai"

    post oauth_authorization_path, params: authorize_params(client_id)
    code = Rack::Utils.parse_query(URI.parse(response.location).query).fetch("code")

    post oauth_token_path, params: {
      grant_type: "authorization_code",
      code: code,
      client_id: client_id,
      redirect_uri: REDIRECT_URI,
      code_verifier: @verifier,
      resource: account_mcp_url(@account)
    }
    assert_response :success
    token = response.parsed_body["access_token"]
    assert response.parsed_body["refresh_token"]

    tools = mcp_call(@account, token, "tools/list").dig("result", "tools").pluck("name")
    assert_equal %w[ memories_index memories_get memories_create ], tools
    mcp_call(accounts(:ada_personal), token, "tools/list")
    assert_response :unauthorized
  end

  test "PKCE is required" do
    client_id = register_client
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id).except(:code_challenge,
      :code_challenge_method
    )
                                )

    assert_select "h1", "This connection can't continue"
  end

  test "PKCE is required of confidential clients too" do
    client_id = register_client(token_endpoint_auth_method: "client_secret_basic")
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id).except(:code_challenge,
      :code_challenge_method
    )
                                )

    assert_select "h1", "This connection can't continue"
    post oauth_authorization_path, params: authorize_params(client_id).except(:code_challenge,
      :code_challenge_method
    )
    assert_not Doorkeeper::AccessGrant.exists?
  end

  test "the consent screen names the host this request returns to" do
    client_id = register_client(redirect_uris: [
      REDIRECT_URI,
      "https://attacker.example/callback"
    ]
                               )
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id)
      .merge(redirect_uri: "https://attacker.example/callback")
                                )

    assert_select "code", "attacker.example"
  end

  test "a resource that isn't one of the person's accounts is refused" do
    client_id = register_client
    sign_in_as @user

    other_resource = account_mcp_url(accounts(:grace_personal))
    get oauth_authorization_path(authorize_params(client_id).merge(resource: other_resource))

    assert_response :bad_request
    assert_select "h1", "This connector isn't for one of your accounts"
  end

  test "signing in first returns to the consent screen" do
    client_id = register_client

    get oauth_authorization_path(authorize_params(client_id))

    assert_redirected_to new_magic_link_path
  end

  test "a client ID metadata document registers the client on first use" do
    client_id = "https://claude.ai/oauth/claude-code-client-metadata"
    OAuth::Application::MetadataDocument.resolver = Struct.new(:addresses) do
      def getaddresses(_host) = addresses
    end.new([ "160.79.104.10" ])
    stub_request(:get, client_id)
      .with(headers: { "User-Agent" => %r{\AMemory \(\+http://localhost:3000/\)\z} })
      .to_return(headers: { "Content-Type" => "application/json" },
        body: {
          client_id: client_id,
          client_name: "Claude Code",
          redirect_uris: [ REDIRECT_URI ],
          token_endpoint_auth_method: "none"
        }.to_json
      )
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id))

    assert_response :success
    assert_select "h1", "Connect Claude Code to Analytical Engine"
  ensure
    OAuth::Application::MetadataDocument.resolver = Resolv
  end

  private
  def register_client(redirect_uris: [ REDIRECT_URI ], token_endpoint_auth_method: "none")
    post oauth_registrations_path, params: {
      client_name: "Claude",
      redirect_uris: redirect_uris,
      token_endpoint_auth_method: token_endpoint_auth_method
    }.to_json, headers: { "Content-Type" => "application/json" }
    response.parsed_body.fetch("client_id")
  end

  def authorize_params(client_id)
    {
      client_id: client_id,
      redirect_uri: REDIRECT_URI,
      response_type: "code",
      state: "xyz",
      scope: "memory:read memory:write",
      code_challenge: @challenge,
      code_challenge_method: "S256",
      resource: account_mcp_url(@account)
    }
  end
end
