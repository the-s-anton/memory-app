# An assistant registered to connect to MCP servers: through Dynamic Client Registration
# (RFC 7591) or, when its client_id is an HTTPS URL, through its client ID metadata document.
class OAuth::Application < ApplicationRecord
  include ::Doorkeeper::Orm::ActiveRecord::Mixins::Application

  # Client authentication methods we accept at the token endpoint; "none" is a public PKCE client.
  TOKEN_ENDPOINT_AUTH_METHODS = %w[ none client_secret_post client_secret_basic ].freeze
  NAME_LENGTH_LIMIT = 100
  REDIRECT_URI_LIMIT = 10
  REDIRECT_URI_LENGTH_LIMIT = 2048
  # Registration is open, so a registration no one connected with is dropped after this long
  # (config/recurring.yml).
  UNUSED_LIFETIME = 1.day
  # How long a fetched client ID metadata document is trusted before it is fetched again.
  METADATA_DOCUMENT_LIFETIME = 1.day
  InvalidMetadata = Class.new(StandardError)

  scope :unused, -> {
    where(created_at: ...UNUSED_LIFETIME.ago).where.missing(:access_grants, :access_tokens)
  }

  # Registers a client from RFC 7591 metadata. Returns the application, persisted or with errors.
  def self.register(metadata)
    auth_method = metadata.fetch("token_endpoint_auth_method", "client_secret_basic")
    unless auth_method.in?(TOKEN_ENDPOINT_AUTH_METHODS)
      raise InvalidMetadata, "token_endpoint_auth_method must be one of " \
        "#{TOKEN_ENDPOINT_AUTH_METHODS.to_sentence(last_word_connector: " or ")}"
    end

    create(name: name_from(metadata), redirect_uri: redirect_uris_from(metadata).join("\n"),
      scopes: metadata["scope"].to_s, confidential: auth_method != "none"
    )
  end

  # The client whose client_id is the URL of its metadata document, fetched (again) when needed.
  def self.from_metadata_document(url)
    application = find_or_initialize_by(uid: url)
    fresh = application.persisted? && application.updated_at > METADATA_DOCUMENT_LIFETIME.ago
    return application if fresh

    metadata = MetadataDocument.fetch(url)
    if metadata["client_id"] != url
      raise InvalidMetadata,
        "client_id in the document must equal its URL"
    end

    application.update!(name: name_from(metadata),
      redirect_uri: redirect_uris_from(metadata).join("\n"), confidential: false,
      updated_at: Time.current
    )
    application
  end

  def self.name_from(metadata)
    metadata["client_name"].to_s.squish.presence&.truncate(NAME_LENGTH_LIMIT) || "MCP client"
  end

  def self.redirect_uris_from(metadata)
    uris = metadata["redirect_uris"]
    unless uris.is_a?(Array) && uris.any? && uris.size <= REDIRECT_URI_LIMIT &&
        uris.all? { |uri| uri.is_a?(String) && uri.length <= REDIRECT_URI_LENGTH_LIMIT }
      raise InvalidMetadata, "redirect_uris must list 1 to #{REDIRECT_URI_LIMIT} URIs of at most " \
        "#{REDIRECT_URI_LENGTH_LIMIT} characters"
    end

    uris
  end
  private_class_method :name_from, :redirect_uris_from
end
