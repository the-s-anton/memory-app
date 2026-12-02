class AddPurposeToAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :purpose, :string, null: false, default: ""
  end
end
