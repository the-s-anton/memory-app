require "test_helper"

class SiteIconsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
  end

  test "a site's icon comes from our server, cached by the browser for a week" do
    stub_request(:get, /favicons/).to_return(status: 200, body: "PNG",
      headers: { "Content-Type" => "image/png" }
    )

    get site_icon_path("example.com")

    assert_response :success
    assert_equal [ "PNG", "image/png" ], [ response.body, response.media_type ]
    assert_match "max-age=#{1.week.to_i}", response.headers["Cache-Control"]
  end

  test "a name that is not a public domain is not found" do
    get site_icon_path("localhost")

    assert_response :not_found
  end
end
