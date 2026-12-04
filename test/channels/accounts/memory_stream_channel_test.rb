require "test_helper"

class Accounts::MemoryStreamChannelTest < ActionCable::Channel::TestCase
  test "a member hears their account's page refreshes" do
    stub_connection current_user: users(:ada)

    subscribe account_id: accounts(:analytical_engine).id

    assert subscription.confirmed?
    assert_has_stream Turbo::StreamsChannel.verified_stream_name(
      Turbo::StreamsChannel.signed_stream_name([ accounts(:analytical_engine), :memory ])
    )
  end

  test "someone removed from the account can't listen any more" do
    memberships(:ada_analytical_engine).update!(removed_at: Time.current)
    stub_connection current_user: users(:ada)

    subscribe account_id: accounts(:analytical_engine).id

    assert subscription.rejected?
  end
end
