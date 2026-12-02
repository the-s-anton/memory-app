class CreateSkillVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :skill_versions, id: :uuid do |t|
      t.references :skill, null: false, type: :uuid, foreign_key: { on_delete: :cascade }
      t.references :editor, type: :uuid,
        foreign_key: { to_table: :memberships, on_delete: :nullify }
      t.string :description, null: false
      t.string :category, null: false
      t.text :body, null: false
      t.datetime :created_at, null: false
    end
  end
end
