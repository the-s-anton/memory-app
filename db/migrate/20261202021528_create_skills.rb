class CreateSkills < ActiveRecord::Migration[8.1]
  def change
    create_table :skills, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid
      t.string :name, null: false
      t.string :description, null: false
      t.string :category, null: false
      t.text :body, null: false
      t.string :library_name
      t.references :creator, foreign_key: { to_table: :memberships, on_delete: :nullify },
        type: :uuid

      t.timestamps
    end
    add_index :skills, %i[ account_id name ], unique: true
  end
end
