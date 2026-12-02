require "test_helper"

class User::EmailAddressTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "a new user signs in with their first address, which is primary" do
    user = User.create!(email_address: "Linus@Example.com")

    assert_equal [ "linus@example.com" ], user.email_addresses.pluck(:email_address)
    assert user.email_addresses.sole.primary?
  end

  test "any of a person's addresses finds them" do
    users(:ada).email_addresses.create!(email_address: "ada@engines.example")

    assert_equal users(:ada), User.with_email_address(" ADA@engines.example ").sole
    assert_equal users(:ada), User.with_email_address("ada@example.com").sole
    assert_empty User.with_email_address("nobody@example.com")
  end

  test "another address can become primary, where notifications go" do
    work = users(:ada).email_addresses.create!(email_address: "ada@engines.example")

    work.make_primary

    assert_equal "ada@engines.example", users(:ada).reload.email_address
    assert work.primary?
  end

  test "the primary address can't be removed, another one can" do
    work = users(:ada).email_addresses.create!(email_address: "ada@engines.example")
    primary = user_email_addresses(:ada)

    assert_not primary.remove
    assert_includes primary.errors[:base], "Make another address primary before removing this one"
    assert work.remove
    assert_equal [ "ada@example.com" ], users(:ada).email_addresses.pluck(:email_address)
  end

  test "making an address primary tells the address that was" do
    work = users(:ada).email_addresses.create!(email_address: "ada@engines.example")

    assert_enqueued_email_with User::EmailAddressMailer, :made_primary,
      args: [ users(:ada), "ada@example.com" ] do
      work.make_primary
    end
  end

  test "removing an address tells it and the primary address" do
    work = users(:ada).email_addresses.create!(email_address: "ada@engines.example")

    assert_enqueued_email_with User::EmailAddressMailer, :removed,
      args: [ users(:ada), "ada@engines.example" ] do
      work.remove
    end
  end
end
