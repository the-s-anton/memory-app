class AddAssistantConnectionToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :assistant_connected_at, :datetime
    add_column :users, :assistant_name, :string
  end
end
