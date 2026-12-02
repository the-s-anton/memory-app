# Search embeds each page as ~150-word chunks. Chunks carry their account so Postgres can choose
# between an exact scan of one account's chunks and the HNSW index with iterative scans.
class CreateMemoryChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_chunks, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: true
      t.references :memory, null: false, type: :uuid, foreign_key: { on_delete: :cascade },
        index: false
      t.integer :position, null: false
      t.text :content, null: false
      t.string :digest, null: false
      t.halfvec :embedding, limit: 1536, null: false,
        index: { using: :hnsw, opclass: :halfvec_cosine_ops }
      t.string :embedding_model, null: false

      t.timestamps

      t.index %i[ memory_id position ], unique: true
    end
  end
end
