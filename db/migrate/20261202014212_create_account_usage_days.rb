# One row per account, member, assistant and day: how often that assistant searched, read and
# saved for that member. Counted as calls arrive, so analytics read a few rows, never call logs.
class CreateAccountUsageDays < ActiveRecord::Migration[8.1]
  def change
    create_table :account_usage_days, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :membership, null: false, foreign_key: true, type: :uuid
      t.date :date, null: false
      t.string :assistant, null: false
      t.integer :searches, default: 0, null: false
      t.integer :missed_searches, default: 0, null: false
      t.integer :reads, default: 0, null: false
      t.integer :saves, default: 0, null: false

      t.timestamps
    end
    add_index :account_usage_days, %i[ account_id date membership_id assistant ], unique: true,
      name: "index_account_usage_days_uniqueness"
  end
end
