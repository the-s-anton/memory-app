class MagicLink < ApplicationRecord
  EXPIRES_IN = 15.minutes

  has_secure_token
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }

  scope :active, -> { where(expires_at: Time.current..) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  before_create { self.expires_at = EXPIRES_IN.from_now }
  after_create_commit { self.class.expired.delete_all }

  def self.consume(token)
    transaction do
      active.lock.find_by(token: token)&.consume
    end
  end

  def consume
    destroy!
    # Falls back to create_or_find_by!, so a concurrent first sign-in finds the winner's row.
    User.find_or_create_by!(email_address: email_address)
  end
end
