require "test_helper"
require Rails.root.join("db/migrate/20261201194913_bind_refreshed_oauth_tokens_to_their_account")

# During the release that added account_id, the old app version still served refreshes and
# minted tokens without it; every later refresh copied the gap and the connector was locked out.
class OAuth::RefreshedTokenBindingTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_analytical_engine)
    @application = OAuth::Application.create!(name: "Claude",
      redirect_uri: "https://claude.ai/api/mcp/auth_callback", confidential: false
    )
  end

  test "tokens refreshed from an account's token are bound to that account again" do
    bound = issue(account_id: @membership.account_id)
    unbound = issue(previous: bound)
    later = issue(previous: unbound)
    person_wide = issue

    ActiveRecord::Migration.suppress_messages { BindRefreshedOAuthTokensToTheirAccount.new.migrate(:up) }

    assert_equal [ @membership.account_id ] * 3 + [ nil ],
      [ bound, unbound, later, person_wide ].map { |token| token.reload.account_id }
  end

  private
  def issue(account_id: nil, previous: nil)
    Doorkeeper::AccessToken.create!(application: @application,
      resource_owner_id: @membership.user_id, account_id: account_id, scopes: "memory:read",
      expires_in: 2.hours, use_refresh_token: true,
      previous_refresh_token: previous&.refresh_token.to_s
    )
  end
end
