class CreateAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :accounts, id: :uuid do |t|
      t.string :name, null: false
      t.boolean :personal, null: false, default: false
      # What it's for, in a sentence; every assistant's instructions list it.
      t.string :purpose, null: false, default: ""

      # Counter caches, so the dashboard and analytics never count rows on page load.
      t.jsonb :memory_kind_counts, null: false, default: {}
      t.integer :memory_changes_count, null: false, default: 0
      t.integer :skills_count, null: false, default: 0

      t.datetime :onboarded_at
      t.datetime :memories_maintained_at
      t.datetime :deleted_at

      t.timestamps
    end
  end
end
