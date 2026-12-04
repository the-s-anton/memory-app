# One signed-in browser. It ends after IDLE_TIMEOUT without use (BROWSER_IDLE_TIMEOUT when the
# person didn't ask to stay signed in), and at ABSOLUTE_TIMEOUT whatever its use, so a stolen
# cookie stops working and a new magic link proves the address again. It remembers the address
# whose link started it, so removing that address ends it.
class Session < ApplicationRecord
  IDLE_TIMEOUT = 30.days
  BROWSER_IDLE_TIMEOUT = 12.hours
  ABSOLUTE_TIMEOUT = 90.days
  # Activity is recorded at most this often, so ordinary page views don't write.
  ACTIVITY_PRECISION = 1.hour
  # How recent a sign-in must be to prove its address for a change of the primary address.
  PROOF_LIFETIME = 1.hour

  belongs_to :user

  # Deleted with the session by the foreign key.
  has_many :email_verifications, class_name: "User::EmailVerification"

  scope :expired, -> {
    where(created_at: ...ABSOLUTE_TIMEOUT.ago)
      .or(where(remember: true, last_active_at: ...IDLE_TIMEOUT.ago))
      .or(where(remember: false, last_active_at: ...BROWSER_IDLE_TIMEOUT.ago))
  }

  def expired?
    created_at < ABSOLUTE_TIMEOUT.ago || last_active_at < idle_timeout.ago
  end

  # Signed in recently through this address's emailed link: a cookie alone, or a sign-in
  # through an address added later, doesn't prove the person still holds it.
  def proves?(email_address)
    self.email_address == email_address && created_at > PROOF_LIFETIME.ago
  end

  def record_activity
    update_column(:last_active_at, Time.current) if last_active_at < ACTIVITY_PRECISION.ago
  end

  private
  def idle_timeout
    remember? ? IDLE_TIMEOUT : BROWSER_IDLE_TIMEOUT
  end
end
