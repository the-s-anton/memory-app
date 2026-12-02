class CreateUserEmailVerifications < ActiveRecord::Migration[8.1]
  def change
    create_table :user_email_verifications, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :email_address, null: false
      t.string :token, null: false
      t.datetime :expires_at, null: false

      t.timestamps
    end
    add_index :user_email_verifications, :token, unique: true
    add_index :user_email_verifications, :expires_at
  end
end
