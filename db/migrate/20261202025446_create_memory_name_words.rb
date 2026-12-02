# Each account's vocabulary of title and alias words, so a misspelled name in a query is
# compared against a few thousand distinct words instead of every page's title.
class CreateMemoryNameWords < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_name_words, id: :uuid do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.string :word, null: false
    end
    add_index :memory_name_words, %i[ account_id word ], unique: true

    reversible do |direction|
      direction.up do
        execute <<~SQL
          INSERT INTO memory_name_words (account_id, word)
          SELECT DISTINCT account_id, word
          FROM memories, regexp_split_to_table(
            lower(unaccent(title || ' ' || array_to_string(aliases, ' '))), '\\W+') AS word
          WHERE length(word) >= 2
          ON CONFLICT DO NOTHING
        SQL
      end
    end
  end
end
