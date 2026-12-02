require "test_helper"

# Every change to the addresses a person signs in with is announced, so a change they didn't
# make (someone at their unlocked laptop) doesn't go unnoticed.
class User::EmailAddressMailerTest < ActionMailer::TestCase
  setup do
    @ada = users(:ada)
  end

  test "an added address is announced to the primary address" do
    mail = User::EmailAddressMailer.added(@ada, "ada@engines.example")

    assert_equal [ "ada@example.com" ], mail.to
    assert_includes mail.text_part.body.to_s, "ada@engines.example was added"
    assert_includes mail.text_part.body.to_s, "If this wasn't you"
  end

  test "a removed address hears it too, with the primary address" do
    mail = User::EmailAddressMailer.removed(@ada, "ada@engines.example")

    assert_equal %w[ ada@example.com ada@engines.example ], mail.to
  end

  test "a change of primary address goes to the one that was primary" do
    @ada.email_addresses.create!(email_address: "ada@engines.example")
    @ada.update!(email_address: "ada@engines.example")

    mail = User::EmailAddressMailer.made_primary(@ada, "ada@example.com")

    assert_equal %w[ ada@engines.example ada@example.com ], mail.to
    assert_includes mail.html_part.body.to_s, "ada@engines.example"
  end

  test "a merge is announced to the primary address" do
    mail = User::EmailAddressMailer.merged(@ada, "ada@engines.example")

    assert_equal [ "ada@example.com" ], mail.to
    assert_includes mail.text_part.body.to_s, "merged"
  end
end
