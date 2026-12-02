# One row per account, member, assistant and day: how often that assistant searched, read and
# saved for that member. Counted as calls arrive, so analytics read a few rows, never call logs.
class CreateAccountUsageDays < ActiveRecord::Migration[8.1]
  def change
    create_table :account_usage_days, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :membership, null: false, type: :uuid, foreign_key: true
      t.date :date, null: false
      t.string :assistant, null: false
      t.integer :searches, null: false, default: 0
      t.integer :missed_searches, null: false, default: 0
      t.integer :reads, null: false, default: 0
      t.integer :saves, null: false, default: 0

      t.timestamps

      t.index %i[ account_id date membership_id assistant ], unique: true,
        name: :index_account_usage_days_uniqueness
    end
  end
end
