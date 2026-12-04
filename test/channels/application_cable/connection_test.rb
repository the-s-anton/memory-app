require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  test "an expired session can't open a connection" do
    session = users(:ada).sessions.create!(created_at: (Session::ABSOLUTE_TIMEOUT + 1.hour).ago)
    cookies.signed[:session_id] = session.id

    assert_reject_connection { connect }
  end

  test "a live session connects as its person" do
    cookies.signed[:session_id] = users(:ada).sessions.create!.id

    connect

    assert_equal users(:ada), connection.current_user
  end
end
