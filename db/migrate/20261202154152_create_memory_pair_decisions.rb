class CreateMemoryPairDecisions < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_pair_decisions, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true
      # The pair is stored in a fixed order (memory_id < other_memory_id), so each pair has one row.
      t.references :memory, null: false, type: :uuid, foreign_key: { on_delete: :cascade },
        index: false
      t.references :other_memory, null: false, type: :uuid,
        foreign_key: { to_table: :memories, on_delete: :cascade }
      t.string :outcome, null: false
      t.string :evidence_digest, null: false
      t.text :reason, null: false

      t.timestamps

      t.index %i[ memory_id other_memory_id ], unique: true
    end
  end
end
