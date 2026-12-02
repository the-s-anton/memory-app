# One row per account per day: how big memory was that day (a snapshot taken as pages change and
# nightly) and what happened to the saves and pages that day (counted as changes settle).
class CreateAccountMemoryDays < ActiveRecord::Migration[8.1]
  def change
    create_table :account_memory_days, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.date :date, null: false
      t.integer :pages
      t.integer :facts
      t.integer :linked_facts
      t.integer :superseded_facts
      t.integer :stale_pages
      t.integer :saved, null: false, default: 0
      t.integer :rejected, null: false, default: 0
      t.integer :merged, null: false, default: 0
      t.integer :retired, null: false, default: 0
      t.integer :forgotten, null: false, default: 0
      t.jsonb :rejections, null: false, default: {}

      t.timestamps

      t.index %i[ account_id date ], unique: true
    end
  end
end
