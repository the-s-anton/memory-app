# Pages index their dates as words (Memory::DateWords) from now on; existing pages are indexed
# again so date questions find them too.
class IndexMemoryDates < ActiveRecord::Migration[8.1]
  def up
    Memory.find_each do |memory|
      memory.send(:index_words)
      memory.update_columns(search_document: memory.search_document)
    end
  end

  def down
  end
end
