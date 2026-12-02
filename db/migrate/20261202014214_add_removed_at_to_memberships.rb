class AddRemovedAtToMemberships < ActiveRecord::Migration[8.1]
  # Removing someone keeps their membership row so what they wrote stays attributed to them.
  def change
    add_column :memberships, :removed_at, :datetime
  end
end
