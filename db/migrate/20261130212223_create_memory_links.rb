class CreateMemoryLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_links, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :source, null: false, foreign_key: { to_table: :memories }, type: :uuid
      # Empty until a memory with target_slug exists in the account (an unresolved link).
      t.references :target, foreign_key: { to_table: :memories, on_delete: :nullify }, type: :uuid
      t.string :target_slug, null: false
      t.string :relation, null: false
      t.string :origin, null: false, default: "parsed"

      t.timestamps
    end

    add_index :memory_links, %i[ source_id target_slug relation ], unique: true
    add_index :memory_links, %i[ account_id target_slug ]
  end
end
