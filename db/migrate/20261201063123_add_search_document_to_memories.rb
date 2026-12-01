# Keyword search reads a stored, GIN-indexed tsvector instead of building one per page on every
# query, which took 0.6 s at 1,000 pages and 13 s at 25,000. Memory::Searchable keeps it current.
class AddSearchDocumentToMemories < ActiveRecord::Migration[8.1]
  def up
    add_column :memories, :search_document, :tsvector
    execute <<~SQL
      UPDATE memories SET search_document =
        setweight(to_tsvector('english', unaccent(title)), 'A') ||
        setweight(to_tsvector('english', unaccent(array_to_string(aliases, ' '))), 'B') ||
        setweight(to_tsvector('english', unaccent(body)), 'C')
    SQL
    change_column_null :memories, :search_document, false
    add_index :memories, :search_document, using: :gin
  end

  def down
    remove_column :memories, :search_document
  end
end
