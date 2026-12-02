# Every proposed write to memory and what became of it.
class CreateMemoryChanges < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_changes, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :memory, type: :uuid, foreign_key: true
      t.references :submitted_by, type: :uuid, foreign_key: { to_table: :memberships }
      t.string :origin, null: false
      t.string :kind
      t.string :target_slug
      t.text :markdown, null: false
      t.string :source_url
      t.string :status, null: false, default: "pending"
      t.text :decision_reason
      # The rule a rejected change broke, so analytics can say why saves were turned away.
      t.string :rejection_rule
      t.float :confidence
      t.string :model

      t.timestamps

      t.index %i[ account_id status ]
      t.index %i[ account_id created_at ]
    end
  end
end
