# Preview all emails at http://localhost:3000/rails/mailers/user/email_address_mailer
class User::EmailAddressMailerPreview < ActionMailer::Preview
  def added
    User::EmailAddressMailer.added(user, "ada@engines.example")
  end

  def removed
    User::EmailAddressMailer.removed(user, "ada@engines.example")
  end

  def made_primary
    User::EmailAddressMailer.made_primary(user, "ada@old.example")
  end

  def merged
    User::EmailAddressMailer.merged(user, "ada@engines.example")
  end

  private
  def user
    User.new(email_address: "ada@example.com")
  end
end
