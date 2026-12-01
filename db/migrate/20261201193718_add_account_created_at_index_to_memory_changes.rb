class AddAccountCreatedAtIndexToMemoryChanges < ActiveRecord::Migration[8.1]
  # Activity lists newest first and the overview's chart reads the last 30 days, per account.
  def change
    add_index :memory_changes, %i[account_id created_at]
  end
end
