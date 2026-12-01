# While OwnOAuthTokensByUser was releasing, the previous app version still answered refreshes and
# minted tokens without account_id; each later refresh copied the gap, so those account
# connectors were refused. Bind each such token to the account of the token it was refreshed
# from, following the chain until nothing changes. Tokens issued from a grant (no previous
# refresh token) are person-wide on purpose and stay unbound.
class BindRefreshedOAuthTokensToTheirAccount < ActiveRecord::Migration[8.1]
  BIND_SQL = <<~SQL.squish
    UPDATE oauth_access_tokens AS token SET account_id = previous.account_id
    FROM oauth_access_tokens AS previous
    WHERE token.account_id IS NULL AND token.previous_refresh_token <> ''
      AND previous.refresh_token = token.previous_refresh_token
      AND previous.account_id IS NOT NULL
  SQL

  def up
    loop { break if exec_update(BIND_SQL).zero? }
  end

  def down
  end
end
