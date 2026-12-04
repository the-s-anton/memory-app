class AddEmailAddressToSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :sessions, :email_address, :string
  end
end
