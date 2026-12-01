class AddMemoryCountsToAccounts < ActiveRecord::Migration[8.1]
  def change
    change_table :accounts, bulk: true do |t|
      t.jsonb :memory_kind_counts, null: false, default: {}
      t.integer :merged_memories_count, null: false, default: 0
      t.integer :memory_sources_count, null: false, default: 0
      t.integer :memory_changes_count, null: false, default: 0
    end

    reversible do |direction|
      direction.up do
        execute <<~SQL
          UPDATE accounts SET
            memory_kind_counts = COALESCE((
              SELECT jsonb_object_agg(kind, total) FROM (
                SELECT kind, count(*) AS total FROM memories
                WHERE memories.account_id = accounts.id AND status = 'active' GROUP BY kind
              ) kinds
            ), '{}'::jsonb),
            merged_memories_count = (SELECT count(*) FROM memories
              WHERE memories.account_id = accounts.id AND merged_into_id IS NOT NULL),
            memory_sources_count = (SELECT count(DISTINCT source_url) FROM memory_changes
              WHERE memory_changes.account_id = accounts.id AND status = 'applied'
                AND source_url IS NOT NULL),
            memory_changes_count = (SELECT count(*) FROM memory_changes
              WHERE memory_changes.account_id = accounts.id)
        SQL
      end
    end
  end
end
