class CreateAccountInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :account_invitations, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true
      t.references :inviter, null: false, type: :uuid,
        foreign_key: { to_table: :memberships, on_delete: :cascade }
      t.string :email_address, null: false
      t.string :token, null: false, index: { unique: true }
      # An invitation expires a fixed time after it was last sent; sending it again restarts that.
      t.datetime :sent_at, null: false
      t.datetime :accepted_at

      t.timestamps
    end
  end
end
