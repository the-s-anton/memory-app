class AddSentAtToAccountInvitations < ActiveRecord::Migration[8.1]
  # An invitation expires a fixed time after it was last sent; sending it again restarts that.
  def change
    add_column :account_invitations, :sent_at, :datetime
    up_only { execute "UPDATE account_invitations SET sent_at = created_at" }
    change_column_null :account_invitations, :sent_at, false
  end
end
