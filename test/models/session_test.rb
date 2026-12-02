require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "expired lists idle and too-old sessions for the nightly cleanup" do
    user = users(:ada)
    fresh = user.sessions.create!
    idle = user.sessions.create!(last_active_at: (Session::IDLE_TIMEOUT + 1.hour).ago)
    browser_idle = user.sessions.create!(remember: false,
      last_active_at: (Session::BROWSER_IDLE_TIMEOUT + 1.hour).ago
    )
    old = user.sessions.create!(created_at: (Session::ABSOLUTE_TIMEOUT + 1.hour).ago)

    assert_equal [ idle, browser_idle, old ].map(&:id).sort, Session.expired.pluck(:id).sort
    assert_not fresh.expired?
    assert old.expired?
  end
end
