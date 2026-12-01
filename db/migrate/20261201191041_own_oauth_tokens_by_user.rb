# One connector reaches every account its person belongs to, so grants and tokens now belong to
# the user. `account_id` keeps a connector made from an account's own MCP URL bound to that account;
# it is empty for the person-wide connector.
class OwnOAuthTokensByUser < ActiveRecord::Migration[8.1]
  TABLES = %i[ oauth_access_grants oauth_access_tokens ].freeze

  def up
    TABLES.each do |table|
      add_reference table, :account, type: :uuid, foreign_key: { on_delete: :cascade }
      remove_foreign_key table, :memberships, column: :resource_owner_id

      execute <<~SQL.squish
        UPDATE #{table} SET account_id = memberships.account_id,
          resource_owner_id = memberships.user_id
        FROM memberships WHERE memberships.id = #{table}.resource_owner_id
      SQL

      add_foreign_key table, :users, column: :resource_owner_id, on_delete: :cascade
    end
  end

  def down
    TABLES.each do |table|
      remove_foreign_key table, :users, column: :resource_owner_id
      # Person-wide grants and tokens have no single membership to return to.
      execute "DELETE FROM #{table} WHERE account_id IS NULL"
      execute <<~SQL.squish
        UPDATE #{table} SET resource_owner_id = memberships.id
        FROM memberships WHERE memberships.account_id = #{table}.account_id
          AND memberships.user_id = #{table}.resource_owner_id
      SQL
      add_foreign_key table, :memberships, column: :resource_owner_id, on_delete: :cascade
      remove_reference table, :account, foreign_key: true
    end
  end
end
