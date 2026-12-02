# The small icon of a website a page cites, shown beside its source links. Our server asks the
# icon service once per domain and caches the answer, so readers' browsers never contact a third
# party. Only public domain names are looked up; anything else has no icon.
class SiteIcon
  SIZE = 32
  CACHE_FOR = 1.week
  TIMEOUT = 3.seconds
  SIZE_LIMIT = 64.kilobytes
  DOMAIN = /\A(?=.{4,253}\z)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}\z/
  IMAGE_TYPES = %w[
    image/png
    image/x-icon
    image/vnd.microsoft.icon
    image/svg+xml
    image/gif
    image/jpeg
    image/webp
  ].freeze

  FALLBACK_PATH = Rails.root.join("app/javascript/images/site-icon-fallback.svg")

  attr_reader :body, :content_type

  def self.find(domain)
    domain = domain.to_s.downcase.delete_prefix("www.")
    return unless domain.match?(DOMAIN)

    Rails.cache.fetch([ "site_icon", domain ], expires_in: CACHE_FOR) { fetch(domain) }
  end

  # A neutral globe in a muted grey, for sites without an icon.
  def self.fallback
    @fallback ||= new(FALLBACK_PATH.read, "image/svg+xml").freeze
  end

  def self.fetch(domain)
    uri = URI(Rails.configuration.x.site_icon_service)
    uri.query = { domain:, sz: SIZE }.to_query
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT,
      read_timeout: TIMEOUT
    ) { |http| http.get(uri.request_uri) }

    type = response.content_type.to_s
    if response.is_a?(Net::HTTPOK) && IMAGE_TYPES.include?(type) &&
        response.body.bytesize <= SIZE_LIMIT
      new(response.body, type)
    else
      fallback
    end
  rescue Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, IOError, SocketError
    fallback
  end

  def initialize(body, content_type)
    @body = body
    @content_type = content_type
  end

  def ==(other)
    other.is_a?(SiteIcon) && [ body, content_type ] == [ other.body, other.content_type ]
  end
end
