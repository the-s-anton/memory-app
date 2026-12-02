require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "signing up creates a personal account the user owns" do
    user = User.create!(email_address: "linus@example.com")

    membership = user.memberships.sole
    assert membership.owner?
    assert membership.account.personal?
    assert_equal membership.account, user.personal_account
  end

  test "the personal account starts out saying what it's for, so onboarding needn't ask" do
    user = User.create!(email_address: "linus@example.com")

    assert_equal Account::PERSONAL_PURPOSE, user.personal_account.purpose
  end

  test "a user whose personal account cannot be saved is not created" do
    user = User.new(email_address: "linus@example.com")
    user.define_singleton_method(:build_owned_account) do |attributes|
      super(attributes.merge(name: ""))
    end

    assert_no_difference -> { User.count } do
      assert_raises(ActiveRecord::RecordInvalid) { user.save! }
    end
  end

  test "records get time-ordered UUIDv7 primary keys" do
    first = User.create!(email_address: "first@example.com")
    second = User.create!(email_address: "second@example.com")

    assert_match(/\A\h{8}-\h{4}-7\h{3}-[89ab]\h{3}-\h{12}\z/, first.id)
    assert_operator first.id.first(13), :<=, second.id.first(13)
    assert_match(/-7\h{3}-/, first.personal_account.id)
  end

  test "records created within the same millisecond still sort by id in creation order" do
    accounts = 200.times.map { Account.create!(name: "Account") }

    assert_equal accounts.map(&:id), Account.where(id: accounts).order(:id).ids
  end

  test "an owned account is created with the user as its owner" do
    account = users(:grace).build_owned_account(name: "Compilers")
    account.save!

    assert_not account.personal?
    assert account.memberships.sole.owner?
    assert_equal users(:grace), account.memberships.sole.user
  end
end
