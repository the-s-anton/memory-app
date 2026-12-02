# Half-precision vectors halve the chunk table and both HNSW indexes, which is what sizes the
# database plan (the chunk index must stay in memory), at no measurable loss of recall for
# 1536-dimension embeddings.
class StoreEmbeddingsAtHalfPrecision < ActiveRecord::Migration[8.1]
  TABLES = %i[ memory_chunks memories ].freeze

  def up
    TABLES.each do |table|
      remove_index table, :embedding
      change_column table, :embedding, :halfvec, limit: 1536
      add_index table, :embedding, using: :hnsw, opclass: :halfvec_cosine_ops
    end
  end

  def down
    TABLES.each do |table|
      remove_index table, :embedding
      change_column table, :embedding, :vector, limit: 1536
      add_index table, :embedding, using: :hnsw, opclass: :vector_cosine_ops
    end
  end
end
