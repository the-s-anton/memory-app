require "test_helper"

class Account::UsageDayTest < ActiveSupport::TestCase
  test "calls add up per member, assistant and day" do
    membership = memberships(:ada_personal)

    Account::UsageDay.record(membership, assistant: "Claude", searches: 1, missed_searches: 1)
    Account::UsageDay.record(membership, assistant: "Claude", searches: 1)
    Account::UsageDay.record(membership, assistant: "ChatGPT", reads: 1)
    travel 1.day do
      Account::UsageDay.record(membership, assistant: "Claude", saves: 1)
    end

    days = membership.account.usage_days.order(:date, :assistant)
      .pluck(:assistant, :searches, :missed_searches, :reads, :saves)
    assert_equal [ [ "ChatGPT", 0, 0, 1, 0 ], [ "Claude", 2, 1, 0, 0 ], [ "Claude", 0, 0, 0, 1 ] ],
      days
  end
end
