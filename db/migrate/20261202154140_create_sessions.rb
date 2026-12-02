# Sessions expire when idle (last_active_at) and at an absolute age; `remember` says whether the
# person chose to stay signed in on that device.
class CreateSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :sessions, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, foreign_key: true
      t.string :ip_address
      t.string :user_agent
      t.boolean :remember, null: false, default: true
      t.datetime :last_active_at, null: false, default: -> { "CURRENT_TIMESTAMP" }, index: true

      t.timestamps
    end
  end
end
