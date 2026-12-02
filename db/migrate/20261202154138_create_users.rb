class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users, id: :uuid do |t|
      # The primary address, where notifications go; always one of the user's email addresses.
      t.string :email_address, null: false, index: { unique: true }
      t.string :assistant_name
      t.datetime :assistant_connected_at

      t.timestamps
    end
  end
end
