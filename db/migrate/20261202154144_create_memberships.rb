class CreateMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :memberships, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :user, null: false, type: :uuid, foreign_key: true
      t.string :role, null: false, default: "member"
      # Removing someone keeps their membership row so what they wrote stays attributed to them.
      t.datetime :removed_at

      t.timestamps

      t.index %i[ account_id user_id ], unique: true
    end
  end
end
