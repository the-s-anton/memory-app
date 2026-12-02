require "test_helper"

class SiteIconTest < ActiveSupport::TestCase
  setup do
    @cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown { Rails.cache = @cache }

  test "an icon is fetched once from the icon service and then served from the cache" do
    request = stub_request(:get, service_url("example.com"))
      .to_return(status: 200, body: "PNG", headers: { "Content-Type" => "image/png" })

    2.times do
      icon = SiteIcon.find("Example.com")
      assert_equal [ "PNG", "image/png" ], [ icon.body, icon.content_type ]
    end
    assert_requested request, times: 1
  end

  test "a site without an icon, or a failing service, gets the neutral icon" do
    stub_request(:get, service_url("example.org")).to_return(status: 404)
    stub_request(:get, service_url("example.net")).to_timeout

    [ "example.org", "example.net" ].each do |domain|
      assert_equal SiteIcon.fallback, SiteIcon.find(domain)
    end
  end

  test "only public domain names are looked up, never addresses or local names" do
    [ "127.0.0.1", "localhost", "intranet", "a b.com", "-x.com", "x.com:8080" ].each do |domain|
      assert_nil SiteIcon.find(domain), domain
    end
    assert_not_requested :get, /./
  end

  private
  def service_url(domain)
    "#{Rails.configuration.x.site_icon_service}?#{{ domain:, sz: SiteIcon::SIZE }.to_query}"
  end
end
