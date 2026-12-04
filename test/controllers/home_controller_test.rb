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

  test "the hero previews another scene by name, and falls back to the default for anything else" do
    get root_path(scene: "galaxy")
    assert_select "section.night-surface[data-pixel-scene-scene-value=galaxy]"

    get root_path(scene: "<script>")
    assert_select "section[data-pixel-scene-scene-value=valley]"
    assert_select "section.night-surface", count: 0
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
      get "/privacy?lang=en"

      assert_response :moved_permanently
      assert_redirected_to privacy_policy_url(app_url_options.merge(lang: "en"))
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

  def with_site_host(host)
    Rails.configuration.x.site_host = host
    yield
  ensure
    Rails.configuration.x.site_host = nil
  end
end
