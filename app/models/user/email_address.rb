# An address a person signs in with. Each address belongs to one person; the primary one
# (users.email_address) is where notifications go.
class User::EmailAddress < ApplicationRecord
  # Including the primary one: Notion allows five more, as do we.
  LIMIT = 6
  # Links (sign-in, confirmation) one inbox may get an hour, whoever asks, so nobody can flood it.
  LINKS_PER_HOUR = 5
  # Providers that ignore dots in the local part, mapped to one domain.
  DOTLESS_DOMAINS = { "gmail.com" => "gmail.com", "googlemail.com" => "gmail.com" }.freeze

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  belongs_to :user

  # Uniqueness lives in the unique index only, as for users: a concurrent sign-up raises.
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :primary_first, -> {
    joins(:user).order(Arel.sql("users.email_address = user_email_addresses.email_address DESC"),
      :created_at
    )
  }

  # The inbox an address delivers to, for limits only: "Jo.Doe+x@googlemail.com" and
  # "jodoe@gmail.com" are one inbox. Never stored or shown.
  def self.inbox(email_address)
    local, _, domain = email_address.to_s.strip.downcase.rpartition("@")
    local = local.split("+").first.to_s
    if (canonical = DOTLESS_DOMAINS[domain])
      local = local.delete(".")
      domain = canonical
    end
    "#{local}@#{domain}"
  end

  def primary?
    user.email_address == email_address
  end

  # The address that was primary hears of it, in case someone else made the change.
  def make_primary
    previous = user.email_address
    user.update!(email_address: email_address)
    User::EmailAddressMailer.made_primary(user, previous).deliver_later
  end

  def remove
    if primary?
      errors.add(:base, "Make another address primary before removing this one")
      false
    else
      transaction do
        destroy!
        user.sessions.where(email_address:).delete_all
      end
      User::EmailAddressMailer.removed(user, email_address).deliver_later
    end
  end
end
