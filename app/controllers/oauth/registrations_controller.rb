# Dynamic Client Registration (RFC 7591), which Doorkeeper doesn't implement.
class OAuth::RegistrationsController < ActionController::API
  rate_limit to: 20, within: 1.minute, with: -> {
    render json: { error: "slow_down", error_description: "Too many registrations" },
      status: :too_many_requests
  }

  rescue_from OAuth::Application::InvalidMetadata do |error|
    render_error "invalid_client_metadata", error.message
  end

  def create
    application = OAuth::Application.register(client_metadata)

    if application.persisted?
      render json: registration_response(application), status: :created
    else
      error = "invalid_client_metadata"
      error = "invalid_redirect_uri" if application.errors.include?(:redirect_uri)
      render_error error, application.errors.full_messages.to_sentence
    end
  end

  private
  def client_metadata
    metadata = JSON.parse(request.raw_post)
    unless metadata.is_a?(Hash)
      raise OAuth::Application::InvalidMetadata,
        "body must be a JSON object"
    end

    metadata
  rescue JSON::ParserError
    raise OAuth::Application::InvalidMetadata, "body must be JSON"
  end

  def registration_response(application)
    {
      client_id: application.uid,
      client_secret: application.plaintext_secret,
      client_id_issued_at: application.created_at.to_i,
      client_secret_expires_at: (0 if application.confidential?),
      client_name: application.name,
      redirect_uris: application.redirect_uri.split,
      grant_types: %w[ authorization_code refresh_token ],
      response_types: %w[ code ],
      token_endpoint_auth_method: client_metadata.fetch("token_endpoint_auth_method",
        "client_secret_basic"
      ),
      scope: application.scopes.to_s.presence || Doorkeeper.config.scopes.to_s
    }.compact
  end

  def render_error(error, description)
    render json: { error: error, error_description: description }, status: :bad_request
  end
end
