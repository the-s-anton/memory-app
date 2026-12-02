require "test_helper"

class MagicLinksControllerTest < ActionDispatch::IntegrationTest
  test "requesting a link emails it and gives the same answer for any address" do
    [ users(:ada).email_address, "nobody@example.com" ].each do |email_address|
      assert_enqueued_emails 1 do
        post magic_links_path, params: { magic_link: { email_address: } }
      end
      assert_redirected_to new_magic_link_path
      follow_redirect!
      assert_select "[role=status]", /We sent a sign-in link/
    end
  end

  test "after a link is sent the page waits on the inbox instead of asking for an address again" do
    post magic_links_path, params: { magic_link: { email_address: " Ada@Example.com " } }
    follow_redirect!

    assert_select "[role=status]", /ada@example\.com/
    assert_select "input[type=email]", count: 0
    assert_select "a[href=?]", new_magic_link_path, text: "use a different email"

    get new_magic_link_path
    assert_select "input[type=email]"
  end

  test "one address gets a few links an hour however many addresses ask for it" do
    email_address = users(:ada).email_address
    MagicLinksController::ADDRESS_LIMIT.times do |attempt|
      assert_enqueued_emails 1 do
        post magic_links_path, params: { magic_link: { email_address: } },
          env: { "REMOTE_ADDR" => "203.0.113.#{attempt}" }
      end
    end

    assert_no_enqueued_emails do
      post magic_links_path, params: { magic_link: { email_address: email_address.upcase } },
        env: { "REMOTE_ADDR" => "198.51.100.7" }
    end
    assert_redirected_to new_magic_link_path
  end

  test "an invalid address shows the error" do
    assert_no_enqueued_emails do
      post magic_links_path, params: { magic_link: { email_address: "not an email" } }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /is invalid/
  end

  test "opening a link asks to confirm instead of signing in, so mail scanners can't use it up" do
    get magic_link_path(token: magic_links(:ada).token)

    assert_response :success
    assert_select "form[action=?] input[name=token][value=?]", session_path, magic_links(:ada).token
    assert MagicLink.exists?(magic_links(:ada).id)
    assert_nil cookies[:session_id]
  end

  test "the sign-in token stays out of the request log" do
    token = magic_links(:ada).token

    get magic_link_path(token:)

    assert_response :success
    assert_not_includes request.filtered_path, token
  end

  test "an expired link asks for a new one" do
    get magic_link_path(token: magic_links(:expired).token)

    assert_redirected_to new_magic_link_path
  end

  test "a signed-in user is sent home" do
    sign_in_as users(:ada)

    get new_magic_link_path

    assert_redirected_to root_path
  end
end
