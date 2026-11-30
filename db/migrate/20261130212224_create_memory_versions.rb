class CreateMemoryVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_versions, id: :uuid do |t|
      t.references :memory, null: false, foreign_key: true, type: :uuid
      t.references :account, null: false, foreign_key: true, type: :uuid
      # The Memory::Change that replaced this state; its table and foreign key arrive in
      # milestone 3 (docs/plans/memory-v1-build-tasks.md).
      t.uuid :change_id, index: true
      t.string :title, null: false
      t.string :kind, null: false
      t.string :aliases, array: true, null: false, default: []
      t.text :body, null: false

      t.datetime :created_at, null: false
    end
  end
end
