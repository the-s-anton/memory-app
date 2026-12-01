# Authorization server metadata (RFC 8414) for MCP clients discovering how to connect.
class OAuth::AuthorizationServersController < ActionController::API
  def show
    render json: {
      issuer: root_url.chomp("/"),
      authorization_endpoint: oauth_authorization_url,
      token_endpoint: oauth_token_url,
      revocation_endpoint: oauth_revoke_url,
      registration_endpoint: oauth_registrations_url,
      scopes_supported: Doorkeeper.config.scopes.to_a,
      response_types_supported: %w[ code ],
      grant_types_supported: %w[ authorization_code refresh_token ],
      code_challenge_methods_supported: Doorkeeper.config.pkce_code_challenge_methods_supported,
      token_endpoint_auth_methods_supported: OAuth::Application::TOKEN_ENDPOINT_AUTH_METHODS
      # client_id_metadata_document_supported is left out on purpose: when it's advertised,
      # Claude sends its claude.ai document URL, and claude.ai answers 403 to Fly's addresses.
      # Unadvertised, Claude registers instead. Documents still work for clients that send one.
    }
  end
end
