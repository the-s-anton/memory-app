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
