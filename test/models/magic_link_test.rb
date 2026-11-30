require "test_helper"

class MagicLinkTest < ActiveSupport::TestCase
  test "a new link expires after the sign-in window" do
    freeze_time do
      link = MagicLink.create!(email_address: " Linus@Example.com ")

      assert_equal "linus@example.com", link.email_address
      assert_equal MagicLink::EXPIRES_IN.from_now, link.expires_at
      assert link.token.present?
    end
  end

  test "consuming a link signs in its existing user once" do
    assert_equal users(:ada), MagicLink.consume(magic_links(:ada).token)
    assert_nil MagicLink.consume(magic_links(:ada).token)
  end

  test "consuming a link for a new email signs up a user with a personal account" do
    link = MagicLink.create!(email_address: "linus@example.com")

    user = assert_difference -> { User.count } => 1 do
      MagicLink.consume(link.token)
    end

    assert_equal "linus@example.com", user.email_address
    assert user.personal_account.personal?
  end

  test "an expired or unknown link signs in nobody" do
    assert_nil MagicLink.consume(magic_links(:expired).token)
    assert_nil MagicLink.consume("unknown")
  end

  test "creating a link clears expired ones" do
    expired_token = magic_links(:expired).token

    MagicLink.create!(email_address: "linus@example.com")

    assert_not MagicLink.exists?(token: expired_token)
  end
end
