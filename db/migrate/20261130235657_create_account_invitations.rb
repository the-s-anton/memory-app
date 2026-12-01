class CreateAccountInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :account_invitations, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid
      t.references :inviter, null: false,
        foreign_key: { to_table: :memberships, on_delete: :cascade }, type: :uuid
      t.string :email_address, null: false
      t.string :token, null: false
      t.datetime :accepted_at

      t.timestamps
    end
    add_index :account_invitations, :token, unique: true
  end
end
