class CreateMemoryChanges < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_changes, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :memory, foreign_key: true, type: :uuid
      t.references :submitted_by, foreign_key: { to_table: :memberships }, type: :uuid
      t.string :origin, null: false
      t.string :kind
      t.string :target_slug
      t.text :markdown, null: false
      t.string :source_url
      t.string :status, null: false, default: "pending"
      t.text :decision_reason
      t.float :confidence
      t.string :model

      t.timestamps
    end
    add_index :memory_changes, %i[ account_id status ]
  end
end
