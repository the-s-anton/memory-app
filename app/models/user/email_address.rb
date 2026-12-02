# An address a person signs in with. Each address belongs to one person; the primary one
# (users.email_address) is where notifications go.
class User::EmailAddress < ApplicationRecord
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  belongs_to :user

  # Uniqueness lives in the unique index only, as for users: a concurrent sign-up raises.
  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :primary_first, -> {
    joins(:user).order(Arel.sql("users.email_address = user_email_addresses.email_address DESC"),
      :created_at
    )
  }

  def primary?
    user.email_address == email_address
  end

  def make_primary
    user.update!(email_address: email_address)
  end

  def remove
    if primary?
      errors.add(:base, "Make another address primary before removing this one")
      false
    else
      destroy!
    end
  end
end
