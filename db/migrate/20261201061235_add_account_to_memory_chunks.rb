# Semantic search filters chunks by account on the chunk table itself, so Postgres can choose
# between an exact scan of one account's chunks and the HNSW index with iterative scans.
class AddAccountToMemoryChunks < ActiveRecord::Migration[8.1]
  def up
    add_reference :memory_chunks, :account, type: :uuid, foreign_key: true,
      index: false
    execute <<~SQL
      UPDATE memory_chunks SET account_id = memories.account_id
      FROM memories WHERE memories.id = memory_chunks.memory_id
    SQL
    change_column_null :memory_chunks, :account_id, false
    add_index :memory_chunks, :account_id
  end

  def down
    remove_reference :memory_chunks, :account
  end
end
