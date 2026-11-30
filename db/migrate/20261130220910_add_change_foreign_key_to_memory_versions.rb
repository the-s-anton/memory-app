class AddChangeForeignKeyToMemoryVersions < ActiveRecord::Migration[8.1]
  def change
    add_foreign_key :memory_versions, :memory_changes, column: :change_id
  end
end
