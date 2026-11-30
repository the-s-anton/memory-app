# Doorkeeper's consent flow, bound to one account: the client names the account's MCP URL in
# `resource` (RFC 8707, required by MCP), and the token's resource owner is the signed-in
# person's membership there.
class OAuth::AuthorizationsController < Doorkeeper::AuthorizationsController
  before_action :register_client_from_metadata_document, only: :new
  before_action :require_pkce, only: %i[ new create ]

  rescue_from OAuth::Application::InvalidMetadata, ActiveRecord::RecordInvalid,
    with: :render_invalid_client

  private
  # Doorkeeper's resource_owner_authenticator (config/initializers/doorkeeper.rb).
  def connector_membership
    @connector_membership ||= Current.user.memberships.includes(:account).find do |membership|
      account_mcp_url(membership.account) == params[:resource].to_s.chomp("/")
    end || render_unknown_resource
  end

  # Doorkeeper's force_pkce exempts confidential clients; OAuth 2.1 and MCP require PKCE of all.
  def require_pkce
    if params[:code_challenge].blank?
      render :error, status: :bad_request, locals: {
        error_response: Doorkeeper::OAuth::ErrorResponse.new(name: :invalid_request,
          reason: :invalid_code_challenge
        )
      }
    end
  end

  def render_unknown_resource
    render :unknown_resource, status: :bad_request
    nil
  end

  def register_client_from_metadata_document
    OAuth::Application.from_metadata_document(params[:client_id]) if metadata_document_client_id?
  end

  def metadata_document_client_id?
    params[:client_id].to_s.start_with?("https://")
  end

  def render_invalid_client(error)
    @reason = error.message
    render :invalid_client, status: :bad_request
  end
end
