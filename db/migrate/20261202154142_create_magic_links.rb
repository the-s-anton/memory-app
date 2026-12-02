class CreateMagicLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :magic_links, id: :uuid do |t|
      t.string :email_address, null: false
      t.string :token, null: false, index: { unique: true }
      t.datetime :expires_at, null: false, index: true

      t.timestamps
    end
  end
end
