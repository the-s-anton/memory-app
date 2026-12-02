# One row per account per day: how big memory was that day (a snapshot taken as pages change and
# nightly) and what happened to the saves and pages that day (counted as changes settle).
class CreateAccountMemoryDays < ActiveRecord::Migration[8.1]
  def up
    create_table :account_memory_days, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.date :date, null: false
      t.integer :pages
      t.integer :facts
      t.integer :linked_facts
      t.integer :superseded_facts
      t.integer :stale_pages
      t.integer :saved, default: 0, null: false
      t.integer :rejected, default: 0, null: false
      t.integer :merged, default: 0, null: false
      t.integer :retired, default: 0, null: false
      t.integer :forgotten, default: 0, null: false
      t.jsonb :rejections, default: {}, null: false

      t.timestamps
    end
    add_index :account_memory_days, %i[ account_id date ], unique: true

    backfill_changes
    backfill_pages
  end

  def down
    drop_table :account_memory_days
  end

  private
  def backfill_changes
    execute <<~SQL
      INSERT INTO account_memory_days (account_id, date, saved, rejected, merged, retired,
        forgotten, rejections, created_at, updated_at)
      SELECT account_id, date(created_at),
        count(*) FILTER (WHERE status = 'applied' AND origin <> 'maintenance'
          AND kind IN ('create', 'append', 'edit')),
        count(*) FILTER (WHERE status = 'rejected' AND origin <> 'maintenance'),
        count(*) FILTER (WHERE status = 'applied' AND kind = 'merge'),
        count(*) FILTER (WHERE status = 'applied' AND kind = 'archive' AND origin <> 'maintenance'),
        count(*) FILTER (WHERE status = 'applied' AND kind = 'forget'),
        '{}', now(), now()
      FROM memory_changes GROUP BY account_id, date(created_at)
    SQL
    execute <<~SQL
      UPDATE account_memory_days SET rejections = reasons.counts
      FROM (
        SELECT account_id, day, jsonb_object_agg(rejection_rule, total) AS counts
        FROM (
          SELECT account_id, date(created_at) AS day, rejection_rule, count(*) AS total
          FROM memory_changes WHERE status = 'rejected' AND origin <> 'maintenance'
          GROUP BY account_id, date(created_at), rejection_rule
        ) by_rule GROUP BY account_id, day
      ) reasons
      WHERE account_memory_days.account_id = reasons.account_id
        AND account_memory_days.date = reasons.day
    SQL
  end

  # Pages each day: created by then and not yet archived (an archived page's last update is when
  # it was archived). Facts were never counted per day, so they start from today's snapshot.
  def backfill_pages
    execute <<~SQL
      INSERT INTO account_memory_days (account_id, date, pages, created_at, updated_at)
      SELECT accounts.id, day::date,
        (SELECT count(*) FROM memories WHERE memories.account_id = accounts.id
          AND date(memories.created_at) <= day::date
          AND (memories.status = 'active' OR date(memories.updated_at) > day::date)),
        now(), now()
      FROM accounts
      CROSS JOIN LATERAL generate_series(
        (SELECT min(date(created_at)) FROM memories WHERE account_id = accounts.id),
        current_date, interval '1 day') AS day
      ON CONFLICT (account_id, date) DO UPDATE SET pages = excluded.pages
    SQL
    Account.find_each(&:recount_memories)
  end
end
