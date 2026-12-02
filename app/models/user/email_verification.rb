# A link that adds an address to a person once they open it, signed in, in the browser session
# that asked for it: a sign-in link someone else sent can't put their victim in that session.
# Opening it proves they control the address. When another login already signs in with it,
# that proves they control that login too, so the two can be merged, but only when they confirm.
class User::EmailVerification < ApplicationRecord
  EXPIRES_IN = MagicLink::EXPIRES_IN
  MergeRequired = Class.new(StandardError)

  has_secure_token
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  belongs_to :user
  belongs_to :session

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }
  validate :address_must_be_new_to_user, on: :create

  scope :active, -> { where(expires_at: Time.current..) }
  scope :expired, -> { where(expires_at: ...Time.current) }

  before_create { self.expires_at = EXPIRES_IN.from_now }
  after_create_commit :deliver
  after_create_commit { self.class.expired.delete_all }

  # The other login that signs in with this address, if any.
  def holder
    User.with_email_address(email_address).where.not(id: user_id).first
  end

  def confirm(merge: false)
    transaction do
      lock!
      user.email_verifications.where(email_address: email_address).delete_all
      if other = holder
        raise MergeRequired unless merge
        user.merge(other)
      else
        user.email_addresses.find_or_create_by!(email_address: email_address)
      end
    end
  end

  private
  def address_must_be_new_to_user
    if user.email_addresses.exists?(email_address: email_address)
      errors.add(:email_address, "is already yours")
    end
  end

  def deliver
    User::EmailVerificationMailer.verify(self).deliver_later
  end
end
