# Sessions expire when idle (last_active_at) and at an absolute age; `remember` says whether the
# person chose to stay signed in on that device. Existing sessions count as remembered and active
# now, so nobody is signed out by the deploy.
class AddActivityToSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :sessions, :last_active_at, :datetime, null: false, default: -> {
      "CURRENT_TIMESTAMP"
    }
    add_column :sessions, :remember, :boolean, null: false, default: true
    add_index :sessions, :last_active_at
  end
end
