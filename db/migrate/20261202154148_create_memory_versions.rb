class CreateMemoryVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_versions, id: :uuid do |t|
      t.references :memory, null: false, type: :uuid, foreign_key: true
      t.references :account, null: false, type: :uuid, foreign_key: true
      # The change that replaced this state.
      t.references :change, type: :uuid, foreign_key: { to_table: :memory_changes }
      t.string :title, null: false
      t.string :kind, null: false
      t.string :aliases, null: false, default: [], array: true
      t.text :body, null: false
      t.datetime :created_at, null: false
    end
  end
end
