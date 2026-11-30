class CreateMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :memberships, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :user, null: false, foreign_key: true, type: :uuid
      t.string :role, null: false, default: "member"

      t.timestamps

      t.index [ :account_id, :user_id ], unique: true
    end
  end
end
