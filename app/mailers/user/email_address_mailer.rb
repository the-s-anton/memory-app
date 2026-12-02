# Every change to the addresses a person signs in with is announced, as GitHub and Google do, so
# a change they didn't make (someone at their unlocked laptop) doesn't go unnoticed.
class User::EmailAddressMailer < ApplicationMailer
  def added(user, email_address)
    announce user, email_address, to: user.email_address,
      subject: "An email address was added to your login"
  end

  # The removed address hears of it too: it may be the one its owner still reads.
  def removed(user, email_address)
    announce user, email_address, to: [ user.email_address, email_address ],
      subject: "An email address was removed from your login"
  end

  def made_primary(user, previous_email_address)
    announce user, previous_email_address, to: [ user.email_address, previous_email_address ],
      subject: "Your primary email address changed"
  end

  def merged(user, email_address)
    announce user, email_address, to: user.email_address,
      subject: "Another login was merged into yours"
  end

  private
  def announce(user, email_address, to:, subject:)
    @user = user
    @email_address = email_address
    mail to: to, subject: "#{Rails.configuration.x.product_name}: #{subject}"
  end
end
