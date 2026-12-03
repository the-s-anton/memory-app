# Accounts may now keep many skills, so skill search walks an HNSW index of their passages as
# page search does, instead of scanning every passage of the account.
class AddEmbeddingIndexToSkillChunks < ActiveRecord::Migration[8.1]
  def change
    add_index :skill_chunks, :embedding, using: :hnsw, opclass: :halfvec_cosine_ops
  end
end
