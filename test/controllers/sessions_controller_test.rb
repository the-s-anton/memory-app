require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "a valid link signs the user in" do
    post session_path, params: { token: magic_links(:ada).token }

    assert_redirected_to root_path
    assert cookies[:session_id]
    follow_redirect!
    assert_redirected_to account_root_path(accounts(:ada_personal))
  end

  test "a used or expired link does not sign in" do
    post session_path, params: { token: magic_links(:expired).token }

    assert_redirected_to new_magic_link_path
    assert_nil cookies[:session_id]
  end

  test "a sign-in after a signed-out form submission goes home, not back to that form's action" do
    delete session_path
    assert_redirected_to new_magic_link_path

    post session_path, params: { token: magic_links(:ada).token }

    assert_redirected_to root_path
  end

  test "signing out" do
    sign_in_as users(:ada)

    delete session_path

    assert_redirected_to new_magic_link_path
    assert_empty cookies[:session_id]
  end
end
