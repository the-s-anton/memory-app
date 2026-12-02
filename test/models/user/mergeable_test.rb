require "test_helper"

# Two logins of one person become one: the survivor takes the other's addresses and accounts.
# Only called once the person proved they control an address of the other login.
class User::MergeableTest < ActiveSupport::TestCase
  setup do
    @ada = users(:ada)
    @grace = users(:grace)
  end

  test "merging takes the other login's addresses and accounts, then deletes it" do
    team = @grace.build_owned_account(name: "Compilers").tap(&:save!)
    session = @grace.sessions.create!

    @ada.merge(@grace)

    assert_not User.exists?(@grace.id)
    assert_not Session.exists?(session.id)
    assert_equal %w[ ada@example.com grace@example.com ],
      @ada.email_addresses.order(:email_address).pluck(:email_address)
    assert_equal "ada@example.com", @ada.reload.email_address
    assert @ada.memberships.find_by!(account: team).owner?
    assert_equal accounts(:ada_personal), @ada.personal_account
  end

  test "the other login's personal account stays, as an ordinary account, when it holds memory" do
    @ada.merge(@grace)

    kept = accounts(:grace_personal).reload
    assert_not kept.personal?
    assert_equal "Personal (grace@example.com)", kept.name
    assert @ada.memberships.find_by!(account: kept).owner?
  end

  test "an empty personal account of the other login is deleted" do
    other = User.create!(email_address: "new@example.com")
    empty = other.personal_account

    @ada.merge(other)

    assert empty.reload.deleted?
    assert_not @ada.reload.accounts.include?(empty)
  end

  test "the other login's assistants lose access and must connect again" do
    token = Doorkeeper::AccessToken.create!(application: OAuth::Application.create!(
      name: "Claude", redirect_uri: "https://claude.ai/callback", confidential: false
    ), resource_owner_id: @grace.id, scopes: "memory:read", expires_in: 2.hours
    )

    @ada.merge(@grace)

    assert_not Doorkeeper::AccessToken.exists?(token.id)
  end

  test "logins that share an account can't be merged" do
    accounts(:analytical_engine).all_memberships.create!(user: @grace, removed_at: Time.current)

    assert_not @ada.mergeable_with?(@grace)
    assert_equal [ accounts(:analytical_engine) ], @ada.accounts_shared_with(@grace)
    assert_raises(User::Mergeable::SharedAccounts) { @ada.merge(@grace) }
    assert User.exists?(@grace.id)
  end
end
