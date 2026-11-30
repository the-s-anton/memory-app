require "test_helper"

class MagicLink::ConcurrentSignUpTest < ActiveSupport::TestCase
  # Two sign-in links for one new email can be confirmed at the same moment. The
  # competing sign-up commits from a second connection right after our lookup misses.
  self.use_transactional_tests = false

  EMAIL_ADDRESS = "concurrent@example.com"

  teardown do
    User.where(email_address: EMAIL_ADDRESS).find_each do |user|
      user.accounts.each(&:destroy!)
      user.destroy!
    end
  end

  test "a sign-up for the same email committing after our lookup still signs that user in" do
    link = MagicLink.create!(email_address: EMAIL_ADDRESS)
    competitor = nil
    lookup = ->(*, payload) do
      if competitor.nil? && payload[:sql].match?(/\ASELECT "users"/)
        competitor = Thread.new { User.create!(email_address: EMAIL_ADDRESS) }.join
      end
    end

    user = ActiveSupport::Notifications.subscribed(lookup, "sql.active_record") do
      MagicLink.consume(link.token)
    end

    assert_equal User.find_by!(email_address: EMAIL_ADDRESS), user
  end
end
