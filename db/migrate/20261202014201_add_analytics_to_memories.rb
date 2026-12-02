# Each page keeps its own fact counts (taken from its body as it is saved) and how often
# assistants read it, so analytics never parse pages or count reads on page load.
class AddAnalyticsToMemories < ActiveRecord::Migration[8.1]
  def up
    change_table :memories, bulk: true do |t|
      t.integer :facts_count, default: 0, null: false
      t.integer :linked_facts_count, default: 0, null: false
      t.integer :superseded_facts_count, default: 0, null: false
      t.integer :reads_count, default: 0, null: false
      t.datetime :last_read_at
    end
    add_index :memories, %i[ account_id reads_count ]

    Memory.reset_column_information
    Memory.select(:id, :body).find_each do |memory|
      Memory.where(id: memory.id).update_all(Memory.fact_counts(memory.body))
    end
  end

  def down
    remove_index :memories, %i[ account_id reads_count ]
    change_table :memories, bulk: true do |t|
      t.remove :facts_count, :linked_facts_count, :superseded_facts_count, :reads_count,
        :last_read_at
    end
  end
end
