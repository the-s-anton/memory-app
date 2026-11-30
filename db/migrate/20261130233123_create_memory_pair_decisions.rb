class CreateMemoryPairDecisions < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_pair_decisions, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      # Bookkeeping that goes with either page. The pair is stored in a fixed order
      # (memory_id < other_memory_id), so each pair has one row.
      t.references :memory, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.references :other_memory, null: false,
        foreign_key: { to_table: :memories, on_delete: :cascade }, type: :uuid
      t.string :outcome, null: false
      t.string :evidence_digest, null: false
      t.text :reason, null: false

      t.timestamps
    end

    add_index :memory_pair_decisions, %i[ memory_id other_memory_id ], unique: true
    add_index :memory_pair_decisions, :account_id
  end
end
