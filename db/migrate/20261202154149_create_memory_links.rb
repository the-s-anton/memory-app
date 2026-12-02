class CreateMemoryLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_links, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :source, null: false, type: :uuid, foreign_key: { to_table: :memories },
        index: false
      # Empty until a memory with target_slug exists in the account (an unresolved link).
      t.references :target, type: :uuid,
        foreign_key: { to_table: :memories, on_delete: :nullify }
      t.string :target_slug, null: false
      t.string :relation, null: false
      t.string :origin, null: false, default: "parsed"

      t.timestamps

      t.index %i[ source_id target_slug relation ], unique: true
      t.index %i[ account_id target_slug ]
    end
  end
end
