# An HNSW index keeps semantic search fast however many chunks an account has. Searches filter
# to one account, so they rely on pgvector 0.8's iterative index scans to return enough
# neighbours (Memory.with_iterative_index_scan); this migration refuses older versions.
class AddEmbeddingIndexToMemoryChunks < ActiveRecord::Migration[8.1]
  MINIMUM_PGVECTOR = Gem::Version.new("0.8.0")

  def up
    execute "ALTER EXTENSION vector UPDATE"
    version = select_value("SELECT extversion FROM pg_extension WHERE extname = 'vector'")
    if Gem::Version.new(version) < MINIMUM_PGVECTOR
      raise "pgvector #{version} has no iterative index scans; install #{MINIMUM_PGVECTOR} or later"
    end

    add_index :memory_chunks, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end

  def down
    remove_index :memory_chunks, :embedding
  end
end
