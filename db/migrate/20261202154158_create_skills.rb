# The account's shared skills. An imported skill keeps where it came from and its licence.
class CreateSkills < ActiveRecord::Migration[8.1]
  def change
    create_table :skills, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true, index: false
      t.references :creator, type: :uuid,
        foreign_key: { to_table: :memberships, on_delete: :nullify }
      t.string :name, null: false
      t.string :description, null: false
      t.string :category, null: false
      t.text :body, null: false
      t.string :source_url
      t.string :license

      t.timestamps

      t.index %i[ account_id name ], unique: true
    end
  end
end
