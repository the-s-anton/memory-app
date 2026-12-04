require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "requesting a link emails it and gives the same answer for any address" do
    [ users(:ada).email_address, "nobody@example.com" ].each do |email_address|
      assert_enqueued_emails 1 do
        post session_path, params: { magic_link: { email_address: } }
      end
      assert_redirected_to new_session_path
      follow_redirect!
      assert_select "[role=status]", /We sent a sign-in link/
    end
  end

  test "after a link is sent the page waits on the inbox instead of asking for an address again" do
    post session_path, params: { magic_link: { email_address: " Ada@Example.com " } }
    follow_redirect!

    assert_select "[role=status]", /ada@example\.com/
    assert_select "input[type=email]", count: 0
    assert_select "a[href=?]", new_session_path, text: "use a different email"

    get new_session_path
    assert_select "input[type=email]"
  end

  test "plus and dot aliases of one inbox share its hourly limit" do
    User::EmailAddress::LINKS_PER_HOUR.times do |attempt|
      post session_path, params: { magic_link: { email_address: "jo.doe+#{attempt}@gmail.com" } },
        env: { "REMOTE_ADDR" => "203.0.113.#{attempt}" }
    end

    assert_no_enqueued_emails do
      post session_path, params: { magic_link: { email_address: "j.o.doe+more@googlemail.com" } },
        env: { "REMOTE_ADDR" => "198.51.100.7" }
    end
  end

  test "one address gets a few links an hour however many addresses ask for it" do
    email_address = users(:ada).email_address
    User::EmailAddress::LINKS_PER_HOUR.times do |attempt|
      assert_enqueued_emails 1 do
        post session_path, params: { magic_link: { email_address: } },
          env: { "REMOTE_ADDR" => "203.0.113.#{attempt}" }
      end
    end

    assert_no_enqueued_emails do
      post session_path, params: { magic_link: { email_address: email_address.upcase } },
        env: { "REMOTE_ADDR" => "198.51.100.7" }
    end
    assert_redirected_to new_session_path
  end

  test "an invalid address shows the error" do
    assert_no_enqueued_emails do
      post session_path, params: { magic_link: { email_address: "not an email" } }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /is invalid/
  end

  test "a signed-in user is sent home" do
    sign_in_as users(:ada)

    get new_session_path

    assert_redirected_to root_path
  end

  test "a sign-in after a signed-out form submission goes home, not back to that form's action" do
    delete session_path
    assert_redirected_to new_session_path

    post session_magic_link_path, params: { token: magic_links(:ada).token }

    assert_redirected_to root_path
  end

  test "signing out" do
    sign_in_as users(:ada)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end

  test "an idle session asks to sign in again and is removed" do
    session = users(:ada).sessions.create!(remember: true)
    sign_in_as users(:ada), session: session

    travel Session::IDLE_TIMEOUT + 1.minute do
      get account_root_path(accounts(:ada_personal))

      assert_redirected_to new_session_path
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

      assert_redirected_to new_session_path
    end
  end

  test "a browser-only session expires sooner when idle" do
    session = users(:ada).sessions.create!(remember: false)
    sign_in_as users(:ada), session: session

    travel Session::BROWSER_IDLE_TIMEOUT + 1.minute do
      get account_root_path(accounts(:ada_personal))

      assert_redirected_to new_session_path
    end
  end
end
