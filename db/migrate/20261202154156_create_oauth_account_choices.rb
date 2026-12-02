# The accounts a person chose for one assistant connected at the person-wide MCP URL. With no
# row, the assistant reaches every account they belong to, now and later.
class CreateOAuthAccountChoices < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_account_choices, id: :uuid do |t|
      t.references :user, null: false, type: :uuid, foreign_key: { on_delete: :cascade },
        index: false
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.uuid :account_ids, null: false, array: true

      t.timestamps

      t.index %i[ user_id application_id ], unique: true
      t.check_constraint "cardinality(account_ids) > 0",
        name: "oauth_account_choices_account_ids_present"
    end
  end
end
