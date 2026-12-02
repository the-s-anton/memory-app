# Doorkeeper's consent flow. The client names an MCP URL in `resource` (RFC 8707, required by
# MCP): the person-wide URL, or one account's URL. The token's resource owner is the signed-in
# user; its `account_id` binds it to that one account, or is empty for the person-wide URL. The
# binding always comes from `resource`, never from a parameter the client sent. At the
# person-wide URL the person ticks which of their accounts the assistant reaches.
class OAuth::AuthorizationsController < Doorkeeper::AuthorizationsController
  # Doorkeeper's own layout loads its bundled stylesheet; consent belongs in the app's design.
  layout "application"

  before_action :register_client_from_metadata_document, only: :new
  before_action :require_pkce, only: %i[ new create ]
  before_action :bind_connector_account
  before_action :choose_connector_accounts, only: :create
  helper_method :connector_memberships, :connector_account

  rescue_from OAuth::Application::InvalidMetadata, ActiveRecord::RecordInvalid,
    with: :render_invalid_client

  private
  # Doorkeeper's resource_owner_authenticator (config/initializers/doorkeeper.rb).
  def connector_owner
    connector_memberships.any? ? Current.user : render_unknown_resource
  end

  # The memberships the connector will reach: all of the user's for the person-wide URL, the one
  # for the named account otherwise, none for any other URL.
  def connector_memberships
    @connector_memberships ||= begin
      memberships = Current.user.memberships.alphabetically.to_a
      if requested_resource == mcp_url
        memberships
      else
        memberships.select do |membership|
          account_mcp_url(membership.account) == requested_resource
        end
      end
    end
  end

  def connector_account
    connector_memberships.first&.account unless requested_resource == mcp_url
  end

  def requested_resource
    params[:resource].to_s.chomp("/")
  end

  # Doorkeeper copies `account_id` (custom_access_token_attributes) from these params into the
  # grant, then into every token and refreshed token.
  def bind_connector_account
    params[:account_id] = connector_account&.id
  end

  # The consent form always sends `account_ids` (a blank first entry when nothing is ticked); a
  # request without it, such as a form rendered before account choice existed, reaches every
  # account as before.
  def choose_connector_accounts
    if connector_account.nil? && params.key?(:account_ids) && pre_auth.authorizable? &&
        !Current.user.choose_accounts(pre_auth.client.application, params[:account_ids])
      @account_choice_error = "Choose at least one account for #{pre_auth.client.name} to reach."
      render :new, status: :unprocessable_entity
    end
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
