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

    assert_select "a[href=?]", new_magic_link_path, text: "Get started"
    assert_select "header a[href=?]", new_magic_link_path, text: "Sign in"
  end

  test "pages only run our own scripts and can't be framed" do
    get root_path

    policy = response.headers["Content-Security-Policy"]
    assert_match(/script-src 'self' 'nonce-/, policy)
    assert_includes policy, "object-src 'none'"
    assert_includes policy, "frame-ancestors 'none'"
  end
end
