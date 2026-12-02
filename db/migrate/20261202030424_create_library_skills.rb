class CreateLibrarySkills < ActiveRecord::Migration[8.1]
  def change
    create_table :library_skills, id: :uuid do |t|
      t.string :name, null: false
      t.text :description, null: false
      t.string :category, null: false
      t.text :body, null: false
      t.string :source, null: false
      t.string :license, null: false
      t.string :upstream_url, null: false
      t.string :upstream_commit, null: false

      t.timestamps
    end
    add_index :library_skills, :name, unique: true
    add_index :library_skills, :source
  end
end
