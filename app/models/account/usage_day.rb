# How often one assistant searched, read and saved for one member in one account on one day,
# added up as the calls arrive so analytics read a few rows, never the call log.
class Account::UsageDay < ApplicationRecord
  COUNTERS = %i[ searches missed_searches reads saves ].freeze
  # Model-backed calls one person's assistants make a day across all their accounts, so no one
  # connection (or a stolen token) can run up the model bill. Past the search allowance, search
  # still answers without the reranker; past the save allowance, saves wait for tomorrow.
  DAILY_LIMITS = { searches: 1_000, saves: 200 }.freeze
  ADD_COUNTS = Arel.sql(<<~SQL.squish)
    searches = account_usage_days.searches + excluded.searches,
    missed_searches = account_usage_days.missed_searches + excluded.missed_searches,
    reads = account_usage_days.reads + excluded.reads,
    saves = account_usage_days.saves + excluded.saves,
    updated_at = excluded.updated_at
  SQL

  belongs_to :account
  belongs_to :membership

  def self.limit_reached?(user_id, counter)
    where(membership_id: Membership.where(user_id:).select(:id), date: Date.current)
      .sum(counter) >= DAILY_LIMITS.fetch(counter)
  end

  def self.record(membership, assistant:, **counts)
    counts.assert_valid_keys(*COUNTERS)
    upsert({
      account_id: membership.account_id,
      membership_id: membership.id,
      assistant:,
      date: Date.current,
      **COUNTERS.index_with(0),
      **counts
    },
      unique_by: %i[ account_id date membership_id assistant ], on_duplicate: ADD_COUNTS
          )
  end
end
