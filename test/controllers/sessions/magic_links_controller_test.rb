require "test_helper"

class Sessions::MagicLinksControllerTest < ActionDispatch::IntegrationTest
  test "opening a link asks to confirm instead of signing in, so mail scanners can't use it up" do
    get session_magic_link_path(token: magic_links(:ada).token)

    assert_response :success
    assert_select "form[action=?] input[name=token][value=?]", session_magic_link_path,
      magic_links(:ada).token
    assert MagicLink.exists?(magic_links(:ada).id)
    assert_nil cookies[:session_id]
  end

  test "the sign-in token stays out of the request log" do
    token = magic_links(:ada).token

    get session_magic_link_path(token:)

    assert_response :success
    assert_not_includes request.filtered_path, token
  end

  test "an expired link asks for a new one" do
    get session_magic_link_path(token: magic_links(:expired).token)

    assert_redirected_to new_session_path
  end

  test "a valid link signs the user in" do
    post session_magic_link_path, params: { token: magic_links(:ada).token }

    assert_redirected_to root_path
    assert cookies[:session_id]
    follow_redirect!
    assert_redirected_to account_root_path(accounts(:ada_personal))
    assert_equal magic_links(:ada).email_address,
      users(:ada).sessions.order(:created_at).last.email_address
  end

  test "a used or expired link does not sign in" do
    post session_magic_link_path, params: { token: magic_links(:expired).token }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "the sign-in page offers to stay signed in on this device, ticked" do
    get session_magic_link_path(token: magic_links(:ada).token)

    assert_select "input[type=checkbox][name=remember][checked]"
  end

  test "staying signed in sets a lasting cookie; otherwise it ends with the browser" do
    post session_magic_link_path, params: { token: magic_links(:ada).token, remember: "1" }
    assert Session.order(:created_at).last.remember?
    assert_match(/expires=/i, response.headers["Set-Cookie"].to_s)

    delete session_path
    post session_path, params: { magic_link: { email_address: "ada@example.com" } }
    post session_magic_link_path,
      params: { token: MagicLink.order(:created_at).last.token, remember: "0" }
    assert_not Session.order(:created_at).last.remember?
    assert_no_match(/expires=/i, response.headers["Set-Cookie"].to_s)
  end
end
