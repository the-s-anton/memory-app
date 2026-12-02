# Fetches a client ID metadata document (draft-ietf-oauth-client-id-metadata-document) without
# letting a client_id point our server at internal addresses: HTTPS on port 443 only, every
# resolved address public, the connection pinned to a checked address, no redirects, small bodies.
class OAuth::Application::MetadataDocument
  SIZE_LIMIT = 16.kilobytes
  TIMEOUT = 3.seconds
  # read_timeout restarts with every chunk; a server trickling bytes still stops here.
  TOTAL_TIMEOUT = 10.seconds
  # Shared, documentation, benchmarking and other special-use ranges IPAddr has no predicate for.
  BLOCKED_RANGES = %w[
    0.0.0.0/8
    100.64.0.0/10
    192.0.0.0/24
    192.0.2.0/24
    198.18.0.0/15
    198.51.100.0/24
    203.0.113.0/24
    224.0.0.0/3
    ::/128
    64:ff9b::/96
    100::/64
    2001:db8::/32
    ff00::/8
  ].map { |range| IPAddr.new(range) }.freeze

  class_attribute :resolver, default: Resolv

  def self.fetch(url)
    new(url).fetch
  end

  def initialize(url)
    @uri = URI.parse(url)
  rescue URI::InvalidURIError
    raise OAuth::Application::InvalidMetadata, "client_id is not a valid URL"
  end

  def fetch
    address = public_address
    body = read_body(address)
    JSON.parse(body).tap do |metadata|
      unless metadata.is_a?(Hash)
        raise OAuth::Application::InvalidMetadata,
          "document is not a JSON object"
      end
    end
  rescue JSON::ParserError
    raise OAuth::Application::InvalidMetadata, "document is not valid JSON"
  rescue Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, IOError, SocketError => error
    raise OAuth::Application::InvalidMetadata, "document could not be fetched (#{error.class})"
  end

  private
  def public_address
    unless @uri.is_a?(URI::HTTPS) && @uri.port == 443 && @uri.userinfo.nil? && @uri.path.length > 1
      raise OAuth::Application::InvalidMetadata, "client_id must be an HTTPS URL with a path"
    end

    addresses = resolver.getaddresses(@uri.host).map { |address| IPAddr.new(address) }
    if addresses.empty? || addresses.any? { |address| internal?(address) }
      raise OAuth::Application::InvalidMetadata, "client_id must point to a public host"
    end

    addresses.first.to_s
  end

  def internal?(address)
    address = address.native
    address.private? || address.loopback? || address.link_local? ||
      BLOCKED_RANGES.any? { |range| range.family == address.family && range.include?(address) }
  end

  def read_body(address)
    http = Net::HTTP.new(@uri.host, @uri.port)
    http.ipaddr = address
    http.use_ssl = true
    http.open_timeout = http.read_timeout = http.write_timeout = TIMEOUT.to_i

    http.start do
      http.request(Net::HTTP::Get.new(@uri, "Accept" => "application/json",
        "User-Agent" => user_agent
      )
                  ) do |response|
        unless response.is_a?(Net::HTTPOK)
          raise OAuth::Application::InvalidMetadata, "document answered HTTP #{response.code}"
        end

        return limited_body(response)
      end
    end
  end

  # Named after us, not Ruby's default, which bot filters in front of client sites refuse.
  def user_agent
    url_options = Rails.configuration.action_mailer.default_url_options
    home = Rails.application.routes.url_helpers.root_url(**url_options)
    "#{Rails.configuration.x.product_name} (+#{home})"
  end

  def limited_body(response)
    body = +""
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + TOTAL_TIMEOUT
    response.read_body do |chunk|
      body << chunk
      if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        raise OAuth::Application::InvalidMetadata, "document took too long to arrive"
      end
      if body.bytesize > SIZE_LIMIT
        raise OAuth::Application::InvalidMetadata,
          "document is larger than #{SIZE_LIMIT} bytes"
      end
    end
    body
  end
end
