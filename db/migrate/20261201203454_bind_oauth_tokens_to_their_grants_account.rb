# While OwnOAuthTokensByUser was releasing, the previous app version still answered refreshes and
# minted tokens without account_id; each later refresh copied the gap, so those account
# connectors were refused. Refreshes don't record their predecessor here, but every connector
# registers its own client, so an unbound token takes the account that all of its client's grants
# for that person name. Clients granted the person-wide URL keep unbound tokens.
class BindOAuthTokensToTheirGrantsAccount < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE oauth_access_tokens AS token SET account_id = grants.account_id
      FROM (
        SELECT application_id, resource_owner_id, (array_agg(account_id))[1] AS account_id
        FROM oauth_access_grants GROUP BY application_id, resource_owner_id
        HAVING bool_and(account_id IS NOT NULL) AND count(DISTINCT account_id) = 1
      ) AS grants
      WHERE token.account_id IS NULL AND token.application_id = grants.application_id
        AND token.resource_owner_id = grants.resource_owner_id
    SQL
  end

  def down
  end
end
