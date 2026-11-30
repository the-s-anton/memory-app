class AddMemoriesMaintainedAtToAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :memories_maintained_at, :datetime
  end
end
