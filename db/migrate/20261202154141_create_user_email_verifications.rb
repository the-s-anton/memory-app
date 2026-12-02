# A pending address. Its link works only in the browser session that asked for it.
class CreateUserEmailVerifications < ActiveRecord::Migration[8.1]
  def change
    create_table :user_email_verifications, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :session, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :email_address, null: false
      t.string :token, null: false, index: { unique: true }
      t.datetime :expires_at, null: false, index: true

      t.timestamps
    end
  end
end
