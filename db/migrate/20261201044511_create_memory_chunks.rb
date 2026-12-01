# Search embeds each page as ~150-word chunks; later migrations add the account and HNSW index.
class CreateMemoryChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_chunks, id: :uuid do |t|
      t.references :memory, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.integer :position, null: false
      t.text :content, null: false
      t.string :digest, null: false
      t.vector :embedding, limit: 1536, null: false
      t.string :embedding_model, null: false

      t.timestamps
    end
    add_index :memory_chunks, %i[ memory_id position ], unique: true
  end
end
