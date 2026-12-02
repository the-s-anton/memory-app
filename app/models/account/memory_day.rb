# One account's memory on one day: how big it was (a snapshot retaken as pages change and after
# each nightly maintenance) and what happened to saves and pages that day (tallied as each change
# settles). Analytics read these rows instead of counting pages or changes.
class Account::MemoryDay < ApplicationRecord
  # Why saves were turned away, in the groups people see; any other rule is a formatting problem.
  REJECTION_GROUPS = {
    "secret" => "secret",
    "missing_source" => "no_source",
    "declined" => "declined",
    "low_confidence" => "unsure",
    "too_large" => "too_long",
    "busy_page" => "busy",
    "provider_error" => "busy",
    "provider_unavailable" => "busy"
  }.freeze
  OTHER_REJECTION_GROUP = "format"
  SAVE_KINDS = Memory::Change::KINDS.values_at(:create, :append, :edit).freeze
  SNAPSHOT_COLUMNS = %i[ pages facts linked_facts superseded_facts stale_pages ].freeze
  TALLY_COLUMNS = %i[ saved rejected merged retired forgotten ].freeze
  # Adds a tally row onto the day's row: every count, and each rule's rejections.
  TALLY_UPDATE = Arel.sql(<<~SQL.squish)
    saved = account_memory_days.saved + excluded.saved,
    rejected = account_memory_days.rejected + excluded.rejected,
    merged = account_memory_days.merged + excluded.merged,
    retired = account_memory_days.retired + excluded.retired,
    forgotten = account_memory_days.forgotten + excluded.forgotten,
    rejections = account_memory_days.rejections || coalesce((
      SELECT jsonb_object_agg(rule, count::int +
        coalesce((account_memory_days.rejections ->> rule)::int, 0))
      FROM jsonb_each_text(excluded.rejections) AS added(rule, count)), '{}'::jsonb),
    updated_at = excluded.updated_at
  SQL

  belongs_to :account

  scope :chronologically, -> { order(:date) }

  def self.snapshot(account)
    pages = account.memories.active
    counts = pages.pick(
      Arel.sql("count(*)"),
      Arel.sql("coalesce(sum(facts_count), 0)"),
      Arel.sql("coalesce(sum(linked_facts_count), 0)"),
      Arel.sql("coalesce(sum(superseded_facts_count), 0)"),
      Arel.sql(sanitize_sql([ "count(*) FILTER (WHERE updated_at < ?)", Memory::STALE_AFTER.ago ]))
    )
    upsert({ account_id: account.id, date: Date.current, **SNAPSHOT_COLUMNS.zip(counts).to_h },
      unique_by: %i[ account_id date ]
    )
  end

  # Adds a settled change to its day: a save kept or turned away (and the rule it broke), or
  # upkeep. Maintenance's own edits and the archive that completes a merge aren't counted again.
  def self.tally(change)
    counter = counter_for(change)
    return unless counter

    rejections = counter == :rejected ? { change.rejection_rule => 1 } : {}
    upsert({
      account_id: change.account_id,
      date: change.created_at.to_date,
      **TALLY_COLUMNS.index_with(0),
      counter => 1,
      rejections:
    },
      unique_by: %i[ account_id date ], on_duplicate: TALLY_UPDATE
          )
  end

  def self.counter_for(change)
    return if change.maintenance? && !change.kind_merge?

    if change.rejected?
      :rejected
    elsif change.kind.in?(SAVE_KINDS)
      :saved
    else
      { "merge" => :merged, "archive" => :retired, "forget" => :forgotten }[change.kind]
    end
  end
  private_class_method :counter_for

  def self.rejection_group(rule)
    REJECTION_GROUPS.fetch(rule, OTHER_REJECTION_GROUP)
  end
end
