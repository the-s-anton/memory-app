require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "a newcomer can start from their assistant with the copied prompt" do
    get root_path

    assert_response :success
    assert_select "#assistant-prompt", text: /#{Regexp.escape(setup_url)}/
    assert_select "button[data-action='clipboard#copy']", "Copy prompt"
  end

  test "a newcomer starts by signing in, which creates the account and then guides the setup" do
    get root_path

    assert_select "a[href=?]", new_session_url, text: /Get started/
    assert_select "header a[href=?]", new_session_url, text: "Sign in"
  end

  test "pages only run our own scripts and can't be framed" do
    get root_path

    policy = response.headers["Content-Security-Policy"]
    assert_match(/script-src 'self' 'nonce-/, policy)
    assert_includes policy, "object-src 'none'"
    assert_includes policy, "frame-ancestors 'none'"
  end

  test "with a separate site, the site host serves the home page and links into the app" do
    with_site_host("site.test") do
      host! "site.test"
      get root_path

      assert_response :success
      assert_select "a[href=?]", new_session_url(app_url_options), text: /Get started/
      assert_select "code", text: mcp_url(app_url_options)
    end
  end

  test "with a separate site, the app's own root asks a visitor to sign in" do
    with_site_host("site.test") do
      get root_path

      assert_redirected_to new_session_path
    end
  end

  test "with a separate site, other paths on the site move to the app" do
    with_site_host("site.test") do
      host! "site.test"
      get "/accounts?lang=en"

      assert_response :moved_permanently
      assert_redirected_to url_on(app_url_options[:host], "/accounts?lang=en")
    end
  end

  test "with a separate site, the legal pages live on it in the site's layout" do
    with_site_host("site.test") do
      host! "site.test"

      [ privacy_policy_path, terms_of_service_path ].each do |path|
        get path
        assert_response :success
        assert_select "body.night-surface header a[href=?]", site_root_path(anchor: "how")
        assert_select "footer a[href=?]", path
      end
    end
  end

  test "with a separate site, the app host sends the legal pages to it" do
    with_site_host("site.test") do
      get privacy_policy_path(lang: "en")

      assert_response :moved_permanently
      assert_redirected_to url_on("site.test", "/privacy?lang=en")
    end
  end

  test "with a separate site, the site host takes no writes meant for the app" do
    with_site_host("site.test") do
      host! "site.test"
      post "/mcp"

      assert_response :not_found
    end
  end

  private
  def app_url_options
    Rails.configuration.action_mailer.default_url_options
  end

  def url_on(host, path)
    ActionDispatch::Http::URL.url_for(**app_url_options, host: host, path: path)
  end

  def with_site_host(host)
    Rails.configuration.x.site_host = host
    yield
  ensure
    Rails.configuration.x.site_host = nil
  end
end
