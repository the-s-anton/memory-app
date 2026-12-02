# Doorkeeper's tables for MCP connectors. Grants and tokens belong to the person; account_id binds
# a connector made from an account's own MCP URL to that account and is empty for the person-wide
# connector.
class CreateDoorkeeperTables < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_applications, id: :uuid do |t|
      t.string :name, null: false
      t.string :uid, null: false, index: { unique: true }
      # Public clients (PKCE, no secret) are the norm for MCP connectors.
      t.string :secret
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.boolean :confidential, null: false, default: true

      t.timestamps
    end

    create_table :oauth_access_grants, id: :uuid do |t|
      t.references :resource_owner, null: false, type: :uuid,
        foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.references :account, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :token, null: false, index: { unique: true }
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.string :code_challenge
      t.string :code_challenge_method
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end

    create_table :oauth_access_tokens, id: :uuid do |t|
      t.references :resource_owner, null: false, type: :uuid,
        foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.references :account, type: :uuid, foreign_key: { on_delete: :cascade }
      t.string :token, null: false, index: { unique: true }
      t.string :refresh_token, index: { unique: true }
      # Doorkeeper revokes a used refresh token once its successor's access token is first used.
      t.string :previous_refresh_token, null: false, default: ""
      t.integer :expires_in
      t.string :scopes
      t.datetime :created_at, null: false
      t.datetime :revoked_at
      t.datetime :last_used_at
    end
  end
end
