# OAuth for MCP connectors (docs/plans/memory-v1-tech-plan.md, "MCP server"). The resource owner
# is the signed-in user; `account_id` binds a token made from one account's MCP URL to that
# account and is empty for the person-wide URL (OAuth::AuthorizationsController).
# Scope names are protocol identifiers shared by Doorkeeper, discovery documents and the tools.
Rails.application.config.x.oauth_scopes = { read: "memory:read", write: "memory:write" }.freeze
# Desktop clients such as Claude Code redirect to a loopback address over plain HTTP.
Rails.application.config.x.oauth_loopback_hosts = %w[ localhost 127.0.0.1 ::1 [::1] ].freeze

Doorkeeper.configure do
  orm :active_record

  base_controller "ApplicationController"
  application_class "OAuth::Application"

  # Runs inside OAuth::AuthorizationsController, after sign-in.
  resource_owner_authenticator do
    connector_owner
  end

  # MCP forbids access tokens in query strings, where URLs carry them into logs and history.
  access_token_methods :from_bearer_authorization

  custom_access_token_attributes [ :account_id ]

  grant_flows %w[ authorization_code ]
  force_pkce
  pkce_code_challenge_methods %w[ S256 ]
  use_refresh_token
  access_token_expires_in 2.hours
  authorization_code_expires_in 5.minutes
  hash_token_secrets
  hash_application_secrets

  default_scopes(*Rails.configuration.x.oauth_scopes.values)
  enforce_configured_scopes

  force_ssl_in_redirect_uri ->(uri) { !uri.host.in?(Rails.configuration.x.oauth_loopback_hosts) }
  forbid_redirect_uri ->(uri) { uri.scheme.to_s.downcase.in?(%w[ javascript data vbscript file ]) }
end
