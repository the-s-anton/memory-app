# Each account's vocabulary of title and alias words, so a misspelled name in a query is
# compared against a few thousand distinct words instead of every page's title.
class CreateMemoryNameWords < ActiveRecord::Migration[8.1]
  def change
    create_table :memory_name_words, id: :uuid do |t|
      t.references :account, null: false, type: :uuid, foreign_key: { on_delete: :cascade },
        index: false
      t.string :word, null: false

      t.index %i[ account_id word ], unique: true
    end
  end
end
