# The accounts a person chose for one assistant connected at the person-wide MCP URL. With no
# row, the assistant reaches every account they belong to, now and later.
class CreateOAuthAccountChoices < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_account_choices, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid,
        index: false
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.uuid :account_ids, array: true, null: false

      t.timestamps
    end
    add_index :oauth_account_choices, %i[ user_id application_id ], unique: true
    add_check_constraint :oauth_account_choices, "cardinality(account_ids) > 0",
      name: "oauth_account_choices_account_ids_present"
  end
end
