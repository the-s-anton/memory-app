require "test_helper"

class Account::PurgeJobTest < ActiveJob::TestCase
  test "purging removes a deleted account with its memories, members and connector tokens" do
    account = accounts(:analytical_engine)
    account.memories.create!(creator: memberships(:ada_analytical_engine),
      body: "---\ntitle: Roadmap\nkind: project\n---\nThe engine ships in spring.\n"
    )
    application = OAuth::Application.create!(name: "Claude", redirect_uri: "https://claude.ai/api/mcp/auth_callback")
    Doorkeeper::AccessToken.create!(application: application, resource_owner_id: users(:ada).id,
      account_id: account.id
    )
    account.purge_later

    Account::PurgeJob.perform_now(account)

    assert_not Account.exists?(account.id)
    assert_not Doorkeeper::AccessToken.exists?(account_id: account.id)
    assert users(:ada).reload.personal_account
  end

  test "an account that isn't deleted is never purged" do
    Account::PurgeJob.perform_now(accounts(:analytical_engine))

    assert Account.exists?(accounts(:analytical_engine).id)
  end
end
