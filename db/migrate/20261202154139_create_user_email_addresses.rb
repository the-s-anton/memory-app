# Every address a person signs in with. The composite foreign key makes users.email_address one
# of the person's own addresses.
class CreateUserEmailAddresses < ActiveRecord::Migration[8.1]
  def change
    create_table :user_email_addresses, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, index: false,
        foreign_key: { on_delete: :cascade }
      t.string :email_address, null: false, index: { unique: true }

      t.timestamps

      t.index %i[ user_id email_address ], unique: true
    end

    # Deferred: a new user and its first address are inserted in one transaction, user first.
    add_foreign_key :users, :user_email_addresses, column: %i[ id email_address ],
      primary_key: %i[ user_id email_address ], deferrable: :deferred
  end
end
