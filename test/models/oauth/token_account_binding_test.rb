require "test_helper"
require Rails.root.join("db/migrate/20261201203454_bind_oauth_tokens_to_their_grants_account")

# During the release that added account_id, the old app version still answered refreshes and
# minted tokens without it; every later refresh copied the gap and the connector was refused.
class OAuth::TokenAccountBindingTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_analytical_engine)
  end

  test "a client's unbound tokens take the account all its grants for that person name" do
    account_client = client
    grant(account_client, account_id: @membership.account_id)
    refreshed = token(account_client)
    person_wide_client = client
    grant(person_wide_client)
    person_wide = token(person_wide_client)
    grantless = token(client)

    ActiveRecord::Migration.suppress_messages do
      BindOAuthTokensToTheirGrantsAccount.new.migrate(:up)
    end

    assert_equal [ @membership.account_id, nil, nil ],
      [ refreshed, person_wide, grantless ].map { |token| token.reload.account_id }
  end

  private
  def client
    OAuth::Application.create!(name: "Claude",
      redirect_uri: "https://claude.ai/api/mcp/auth_callback", confidential: false
    )
  end

  def grant(application, account_id: nil)
    Doorkeeper::AccessGrant.create!(application: application,
      resource_owner_id: @membership.user_id, account_id: account_id, scopes: "memory:read",
      expires_in: 5.minutes, redirect_uri: application.redirect_uri
    )
  end

  def token(application)
    Doorkeeper::AccessToken.create!(application: application,
      resource_owner_id: @membership.user_id, scopes: "memory:read", expires_in: 2.hours,
      use_refresh_token: true
    )
  end
end
