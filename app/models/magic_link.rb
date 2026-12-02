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

  # Signs in whoever has this address among theirs, or signs up a new person with it.
  def consume
    destroy!
    User.with_email_address(email_address).first || sign_up
  end

  private
  # A concurrent first sign-in for the same address may commit first: then sign in its user.
  def sign_up
    transaction(requires_new: true) { User.create!(email_address: email_address) }
  rescue ActiveRecord::RecordNotUnique
    User.with_email_address(email_address).sole
  end
end
