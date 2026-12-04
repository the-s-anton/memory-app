require "test_helper"

class OAuth::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "registers a public PKCE client" do
    register client_name: "Claude", redirect_uris: [ "https://claude.ai/api/mcp/auth_callback" ],
      token_endpoint_auth_method: "none", grant_types: %w[ authorization_code refresh_token ]

    assert_response :created
    body = response.parsed_body
    assert_nil body["client_secret"]
    assert_equal [ "Claude", "none", "memory:read memory:write" ],
      body.values_at("client_name", "token_endpoint_auth_method", "scope")
    application = OAuth::Application.find_by!(uid: body["client_id"])
    assert_not application.confidential?
  end

  test "a confidential client receives its secret once and only its hash is stored" do
    register redirect_uris: [ "http://localhost:33418/callback" ]

    assert_response :created
    secret = response.parsed_body["client_secret"]
    assert secret.present?
    assert_not_equal secret, OAuth::Application.last.secret
  end

  test "rejects a redirect URI longer than any real callback" do
    register redirect_uris: [ "https://claude.ai/#{"a" * 5_000}" ],
      token_endpoint_auth_method: "none"

    assert_response :bad_request
    assert_not OAuth::Application.exists?
  end

  test "rejects plain HTTP redirects to other hosts and missing redirect URIs" do
    register redirect_uris: [ "http://evil.example/callback" ], token_endpoint_auth_method: "none"
    assert_response :bad_request
    assert_equal "invalid_redirect_uri", response.parsed_body["error"]

    register client_name: "No redirect"
    assert_response :bad_request
    assert_equal "invalid_client_metadata", response.parsed_body["error"]
  end

  test "rejects scopes the server doesn't offer" do
    register redirect_uris: [ "https://claude.ai/cb" ], token_endpoint_auth_method: "none",
      scope: "admin"

    assert_response :bad_request
  end

  private
  def register(metadata)
    post oauth_registrations_path, params: metadata.to_json,
      headers: { "Content-Type" => "application/json" }
  end
end
