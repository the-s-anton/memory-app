# Every address a person signs in with. users.email_address stays as the primary one (where
# notifications go), and the composite foreign key makes it one of the person's own addresses.
class CreateUserEmailAddresses < ActiveRecord::Migration[8.1]
  def change
    create_table :user_email_addresses, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.string :email_address, null: false

      t.timestamps
    end
    add_index :user_email_addresses, :email_address, unique: true
    add_index :user_email_addresses, %i[ user_id email_address ], unique: true

    reversible do |direction|
      direction.up do
        execute <<~SQL
          INSERT INTO user_email_addresses (id, user_id, email_address, created_at, updated_at)
          SELECT gen_random_uuid(), id, email_address, created_at, created_at FROM users
        SQL
      end
    end

    # Deferred: a new user and its first address are inserted in one transaction, user first.
    add_foreign_key :users, :user_email_addresses, column: %i[ id email_address ],
      primary_key: %i[ user_id email_address ], deferrable: :deferred
  end
end
