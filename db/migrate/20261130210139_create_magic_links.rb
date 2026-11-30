class CreateMagicLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :magic_links, id: :uuid do |t|
      t.string :email_address, null: false
      t.string :token, null: false
      t.datetime :expires_at, null: false

      t.timestamps
    end
    add_index :magic_links, :token, unique: true
    add_index :magic_links, :expires_at
  end
end
