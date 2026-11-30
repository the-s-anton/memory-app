class CreateToolInvocations < ActiveRecord::Migration[8.1]
  def change
    create_table :tool_invocations, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :membership, null: false, foreign_key: true, type: :uuid
      t.string :tool, null: false
      t.string :status, null: false
      t.integer :duration_ms, null: false
      t.jsonb :arguments, null: false, default: {}

      t.timestamps

      t.index [ :account_id, :created_at ]
    end
  end
end
