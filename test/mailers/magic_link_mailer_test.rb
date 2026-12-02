require "test_helper"

class MagicLinkMailerTest < ActionMailer::TestCase
  test "sign_in sends the one-time link to the address it was requested for" do
    mail = MagicLinkMailer.sign_in(magic_links(:ada))

    assert_equal [ "ada@example.com" ], mail.to
    link = Rails.application.routes.url_helpers
      .session_magic_link_path(token: magic_links(:ada).token)
    assert_includes mail.text_part.body.to_s, link
    assert_includes mail.html_part.body.to_s, link
  end

  test "mail comes from the brand, whatever address MAILER_FROM names" do
    mail = MagicLinkMailer.sign_in(magic_links(:ada))

    assert_equal Rails.configuration.x.product_name, mail[:from].addrs.sole.display_name
    assert_includes mail.subject, Rails.configuration.x.product_name
  end
end
