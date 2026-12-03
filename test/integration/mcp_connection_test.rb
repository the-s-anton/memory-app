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
    assert_equal %w[
      search fetch memories_index memories_save memories_forget skills_get skills_save
    ], tools
    mcp_call(accounts(:ada_personal), token, "tools/list")
    assert_response :unauthorized
  end

  test "a client connects once to every account through the person-wide URL" do
    client_id = register_client
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id, resource: mcp_url))
    assert_select "h1", "Connect Claude to your memory"
    assert_select "label", /Personal/

    token = exchange(client_id, resource: mcp_url).fetch("access_token")

    assert_equal Rails.configuration.x.product_name, mcp_call(nil, token, "initialize",
      { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "t", version: "1" } }
    ).dig("result", "serverInfo", "title")
    mcp_call(@account, token, "tools/list")
    assert_response :unauthorized
  end

  test "consenting at the person-wide URL picks which accounts the assistant reaches" do
    client_id = register_client
    sign_in_as @user

    get oauth_authorization_path(authorize_params(client_id, resource: mcp_url))
    assert_select "link[href*=doorkeeper]", count: 0
    assert_select "input[type=checkbox][name='account_ids[]'][checked]", 2
    assert_select "label", /Analytical Engine/

    token = exchange(client_id, resource: mcp_url, account_ids: [ "", @account.id ])
      .fetch("access_token")

    assert_equal [ "Analytical Engine" ], reached_account_names(token)
  end

  test "ticking every account keeps reaching accounts joined later" do
    client_id = register_client
    sign_in_as @user
    token = exchange(client_id, resource: mcp_url,
      account_ids: [ "", @account.id, accounts(:ada_personal).id ]
    ).fetch("access_token")

    later = @user.build_owned_account(name: "Difference Engine").tap(&:save!)

    assert_includes reached_account_names(token), later.name
  end

  test "an assistant can't be connected to no account, or to someone else's" do
    client_id = register_client
    sign_in_as @user

    post oauth_authorization_path,
      params: authorize_params(client_id, resource: mcp_url).merge(account_ids: [ "" ])
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /Choose at least one account/
    assert_equal 0, Doorkeeper::AccessGrant.count

    post oauth_authorization_path, params: authorize_params(client_id, resource: mcp_url)
      .merge(account_ids: [ "", accounts(:grace_personal).id ])
    assert_response :unprocessable_entity
  end

  test "the account a token reaches comes from resource, never from a parameter the client sends" do
    client_id = register_client
    sign_in_as @user

    tokens = [
      authorize_params(client_id).merge(account_id: nil),
      authorize_params(client_id, resource: mcp_url).merge(account_id: @account.id),
      authorize_params(client_id).merge(account_id: accounts(:ada_personal).id)
    ].map do |forged|
      post oauth_authorization_path, params: forged
      Doorkeeper::AccessGrant.order(:created_at).last.account_id
    end

    assert_equal [ @account.id, nil, @account.id ], tokens
  end

  test "a refreshed token stays bound to its account" do
    client_id = register_client
    sign_in_as @user
    refresh_token = exchange(client_id).fetch("refresh_token")

    post oauth_token_path, params: {
      grant_type: "refresh_token", refresh_token: refresh_token, client_id: client_id
    }
    token = response.parsed_body.fetch("access_token")

    mcp_call(@account, token, "tools/list")
    assert_response :success
    mcp_call(nil, token, "tools/list")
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
    assert_select "h1", "This connector isn't for your memory"
  end

  test "signing in first returns to the consent screen" do
    client_id = register_client

    get oauth_authorization_path(authorize_params(client_id))

    assert_redirected_to new_session_path
  end

  test "a client ID metadata document registers the client on first use" do
    client_id = "https://claude.ai/oauth/claude-code-client-metadata"
    OAuth::Application::MetadataDocument.resolver = Struct.new(:addresses) do
      def getaddresses(_host) = addresses
    end.new([ "160.79.104.10" ])
    agent = Rails.configuration.x.product_name
    stub_request(:get, client_id)
      .with(headers: { "User-Agent" => %r{\A#{agent} \(\+http://localhost:3000/\)\z} })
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

  # Consents and exchanges the code, returning the token response.
  def exchange(client_id, resource: account_mcp_url(@account), account_ids: nil)
    params = authorize_params(client_id, resource:)
    params[:account_ids] = account_ids if account_ids
    post oauth_authorization_path, params: params
    code = Rack::Utils.parse_query(URI.parse(response.location).query).fetch("code")
    post oauth_token_path, params: {
      grant_type: "authorization_code",
      code: code,
      client_id: client_id,
      redirect_uri: REDIRECT_URI,
      code_verifier: @verifier,
      resource: resource
    }
    response.parsed_body
  end

  def reached_account_names(token)
    call_tool(nil, token, "memories_index").dig("result", "structuredContent", "accounts")
      .pluck("name")
  end

  def authorize_params(client_id, resource: account_mcp_url(@account))
    {
      client_id: client_id,
      redirect_uri: REDIRECT_URI,
      response_type: "code",
      state: "xyz",
      scope: "memory:read memory:write",
      code_challenge: @challenge,
      code_challenge_method: "S256",
      resource: resource
    }
  end
end
