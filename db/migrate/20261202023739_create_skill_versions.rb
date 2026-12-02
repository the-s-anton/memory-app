class CreateSkillVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :skill_versions, id: :uuid do |t|
      t.references :skill, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :description, null: false
      t.string :category, null: false
      t.text :body, null: false
      t.references :editor, foreign_key: { to_table: :memberships, on_delete: :nullify },
        type: :uuid

      t.datetime :created_at, null: false
    end
  end
end
