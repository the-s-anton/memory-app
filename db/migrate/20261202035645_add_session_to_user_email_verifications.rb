# A verification works only in the browser session that asked for it. Links still open (at most
# 15 minutes old) belong to no session and are dropped; their owners ask again.
class AddSessionToUserEmailVerifications < ActiveRecord::Migration[8.1]
  def change
    reversible { |direction| direction.up { execute "DELETE FROM user_email_verifications" } }
    add_reference :user_email_verifications, :session, null: false, type: :uuid,
      foreign_key: { on_delete: :cascade }
  end
end
