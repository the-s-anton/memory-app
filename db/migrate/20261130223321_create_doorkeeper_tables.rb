# Doorkeeper's tables for MCP connectors. The resource owner is a membership, so a grant or
# token reaches exactly one account and disappears with the membership.
class CreateDoorkeeperTables < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_applications, id: :uuid do |t|
      t.string :name, null: false
      t.string :uid, null: false
      # Public clients (PKCE, no secret) are the norm for MCP connectors.
      t.string :secret
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.boolean :confidential, null: false, default: true
      t.timestamps

      t.index :uid, unique: true
    end

    create_table :oauth_access_grants, id: :uuid do |t|
      t.references :resource_owner, null: false, type: :uuid,
        foreign_key: { to_table: :memberships, on_delete: :cascade }
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.string :token, null: false
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.datetime :created_at, null: false
      t.datetime :revoked_at

      t.index :token, unique: true
    end

    create_table :oauth_access_tokens, id: :uuid do |t|
      t.references :resource_owner, null: false, type: :uuid,
        foreign_key: { to_table: :memberships, on_delete: :cascade }
      t.references :application, null: false, type: :uuid,
        foreign_key: { to_table: :oauth_applications, on_delete: :cascade }
      t.string :token, null: false
      t.string :refresh_token
      t.integer :expires_in
      t.string :scopes
      t.datetime :created_at, null: false
      t.datetime :revoked_at
      # Doorkeeper revokes a used refresh token once its successor's access token is first used.
      t.string :previous_refresh_token, null: false, default: ""

      t.index :token, unique: true
      t.index :refresh_token, unique: true
    end
  end
end
