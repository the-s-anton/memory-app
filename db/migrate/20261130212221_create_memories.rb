class CreateMemories < ActiveRecord::Migration[8.1]
  def change
    create_table :memories, id: :uuid do |t|
      t.references :account, null: false, foreign_key: true, type: :uuid, index: false
      t.references :creator, null: false, foreign_key: { to_table: :memberships }, type: :uuid
      t.string :slug, null: false
      t.string :title, null: false
      t.string :kind, null: false
      t.string :summary, null: false, default: ""
      t.text :body, null: false
      t.string :aliases, array: true, null: false, default: []
      t.string :status, null: false, default: "active"
      t.references :merged_into, foreign_key: { to_table: :memories }, type: :uuid
      t.vector :embedding, limit: 1536
      t.string :embedding_model
      t.string :content_digest, null: false

      t.timestamps
    end

    add_index :memories, %i[ account_id slug ], unique: true
    add_index :memories, %i[ account_id updated_at ]
    add_index :memories, :embedding, using: :hnsw, opclass: :vector_cosine_ops
    add_index :memories, :title, using: :gin, opclass: :gin_trgm_ops
  end
end
