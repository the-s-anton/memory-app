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

  test "the sign-in page offers to stay signed in on this device, ticked" do
    get magic_link_path(token: magic_links(:ada).token)

    assert_select "input[type=checkbox][name=remember][checked]"
  end

  test "staying signed in sets a lasting cookie; otherwise it ends with the browser" do
    post session_path, params: { token: magic_links(:ada).token, remember: "1" }
    assert Session.order(:created_at).last.remember?
    assert_match(/expires=/i, response.headers["Set-Cookie"].to_s)

    delete session_path
    post magic_links_path, params: { magic_link: { email_address: "ada@example.com" } }
    post session_path, params: { token: MagicLink.order(:created_at).last.token, remember: "0" }
    assert_not Session.order(:created_at).last.remember?
    assert_no_match(/expires=/i, response.headers["Set-Cookie"].to_s)
  end

  test "an idle session asks to sign in again and is removed" do
    session = users(:ada).sessions.create!(remember: true)
    sign_in_as users(:ada), session: session

    travel Session::IDLE_TIMEOUT + 1.minute do
      get account_root_path(accounts(:ada_personal))

      assert_redirected_to new_magic_link_path
      assert_not Session.exists?(session.id)
    end
  end

  test "a session used every day still ends at the absolute limit" do
    session = users(:ada).sessions.create!(remember: true)
    sign_in_as users(:ada), session: session

    (Session::ABSOLUTE_TIMEOUT / 1.day / 7).to_i.times do |week|
      travel_to (week + 1).weeks.from_now - 1.hour do
        get account_root_path(accounts(:ada_personal))
        assert_response :success
      end
    end
    travel Session::ABSOLUTE_TIMEOUT + 1.minute do
      get account_root_path(accounts(:ada_personal))

      assert_redirected_to new_magic_link_path
    end
  end

  test "a browser-only session expires sooner when idle" do
    session = users(:ada).sessions.create!(remember: false)
    sign_in_as users(:ada), session: session

    travel Session::BROWSER_IDLE_TIMEOUT + 1.minute do
      get account_root_path(accounts(:ada_personal))

      assert_redirected_to new_magic_link_path
    end
  end
end
