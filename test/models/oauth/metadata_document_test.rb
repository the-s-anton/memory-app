require "test_helper"

class OAuth::Application::MetadataDocumentTest < ActiveSupport::TestCase
  Resolver = Struct.new(:addresses) do
    def getaddresses(_host) = addresses
  end

  teardown { OAuth::Application::MetadataDocument.resolver = Resolv }

  test "refuses client IDs that resolve to internal addresses" do
    [
      "127.0.0.1",
      "10.0.0.5",
      "169.254.169.254",
      "::1",
      "fd00::1",
      "::ffff:127.0.0.1",
      "100.64.0.1"
    ].each do |address|
      OAuth::Application::MetadataDocument.resolver = Resolver.new([ address ])

      error = assert_raises(OAuth::Application::InvalidMetadata) do
        OAuth::Application::MetadataDocument.fetch("https://client.example/metadata.json")
      end
      assert_match(/public host/, error.message, address)
    end
  end

  test "refuses non-HTTPS URLs and other ports" do
    [
      "http://client.example/metadata.json",
      "https://client.example:8443/metadata.json",
      "https://client.example"
    ].each do |url|
      assert_raises(OAuth::Application::InvalidMetadata, url) { OAuth::Application::MetadataDocument.fetch(url) }
    end
  end

  test "a document naming a different client_id is not trusted" do
    url = "https://client.example/metadata.json"
    OAuth::Application::MetadataDocument.resolver = Resolver.new([ "93.184.215.14" ])
    stub_request(:get,
      url
    ).to_return(body: {
      client_id: "https://other.example/m",
      redirect_uris: [ "https://a.example/cb" ]
    }.to_json
               )

    assert_raises(OAuth::Application::InvalidMetadata) { OAuth::Application.from_metadata_document(url) }
    assert_not OAuth::Application.exists?(uid: url)
  end
end
