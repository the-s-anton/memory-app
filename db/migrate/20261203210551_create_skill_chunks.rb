# ~150-word passages of a skill with their embeddings, so search can match a skill by meaning
# however long it is. An account holds at most Skill::ACCOUNT_LIMIT skills, so search scans an
# account's chunks exactly through the account index; no vector index is needed.
class CreateSkillChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :skill_chunks, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid
      t.references :skill, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.integer :position, null: false
      t.text :content, null: false
      t.string :digest, null: false
      t.halfvec :embedding, limit: 1536, null: false
      t.string :embedding_model, null: false

      t.timestamps
    end
    add_index :skill_chunks, %i[ skill_id position ], unique: true
  end
end
