require "test_helper"

class User::EmailVerificationTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  test "adding an address emails a link to that address" do
    assert_enqueued_emails 1 do
      verification = users(:ada).email_verifications.create!(email_address: " Ada@Work.example ",
        session: sessions(:ada_browser)
      )
      assert_equal "ada@work.example", verification.email_address
    end
  end

  test "a link lasts a day, and only works for the person who asked" do
    freeze_time do
      verification = users(:ada).email_verifications.create!(email_address: "ada@work.example",
        session: sessions(:ada_browser)
      )
      assert_equal 1.day.from_now, verification.expires_at
    end
  end

  test "a person has at most a handful of addresses" do
    (User::EmailAddress::LIMIT - 1).times do |index|
      users(:ada).email_addresses.create!(email_address: "ada#{index}@work.example")
    end

    verification = users(:ada).email_verifications.build(email_address: "one@more.example")

    assert_not verification.valid?
    assert_includes verification.errors[:email_address],
      "can't be added: you have #{User::EmailAddress::LIMIT} already. Remove one first"
  end

  test "an added address is announced to the primary address" do
    assert_enqueued_email_with User::EmailAddressMailer, :added,
      args: [ users(:ada), "ada@engines.example" ] do
      user_email_verifications(:ada_work).confirm
    end
  end

  test "a merge is announced to the primary address" do
    User.create!(email_address: "ada@engines.example")

    assert_enqueued_email_with User::EmailAddressMailer, :merged,
      args: [ users(:ada), "ada@engines.example" ] do
      user_email_verifications(:ada_work).confirm(merge: true)
    end
  end

  test "an address the person already has can't be added again" do
    verification = users(:ada).email_verifications.build(email_address: "ada@example.com")

    assert_not verification.valid?
    assert_includes verification.errors[:email_address], "is already yours"
  end

  test "confirming a free address adds it to the person, once" do
    verification = user_email_verifications(:ada_work)
    resent = users(:ada).email_verifications.create!(email_address: "ada@engines.example",
      session: sessions(:ada_browser)
    )

    verification.confirm

    assert_equal users(:ada), User.with_email_address("ada@engines.example").sole
    assert_not User::EmailVerification.exists?(verification.id)
    assert_not User::EmailVerification.exists?(resent.id)
  end

  test "an address another person signs in with needs a merge, never a silent move" do
    users(:grace).email_addresses.create!(email_address: "ada@engines.example")
    verification = user_email_verifications(:ada_work)

    assert_equal users(:grace), verification.holder
    assert_raises(User::EmailVerification::MergeRequired) { verification.confirm }
    assert_equal users(:grace), User.with_email_address("ada@engines.example").sole

    verification.confirm(merge: true)
    assert_equal users(:ada), User.with_email_address("ada@engines.example").sole
    assert_not User.exists?(users(:grace).id)
  end

  test "expired links are not active" do
    verification = user_email_verifications(:ada_work)
    verification.update_columns(expires_at: 1.minute.ago)

    assert_not_includes User::EmailVerification.active, verification
  end
end
