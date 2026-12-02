# A page that absorbed duplicates can be deleted (with its account, or forgotten) without the
# archived duplicates' pointer to it blocking the delete.
class NullifyMergedIntoOnDelete < ActiveRecord::Migration[8.1]
  def change
    remove_foreign_key :memories, :memories, column: :merged_into_id
    add_foreign_key :memories, :memories, column: :merged_into_id, on_delete: :nullify
  end
end
