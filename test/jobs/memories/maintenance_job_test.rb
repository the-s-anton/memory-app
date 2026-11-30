require "test_helper"

class Memories::MaintenanceJobTest < ActiveJob::TestCase
  test "the nightly run maintains each account in its own job" do
    assert_enqueued_jobs Account.count, only: Memories::MaintenanceJob do
      Memories::MaintenanceJob.perform_now
    end
  end

  test "maintaining an account remembers when the run started" do
    account = accounts(:ada_personal)

    night = Time.utc(2026, 12, 1, 3)

    travel_to(night) { Memories::MaintenanceJob.perform_now(account) }

    assert_equal night, account.reload.memories_maintained_at
  end
end
