class Account::Invitation < ApplicationRecord
  EXPIRES_IN = 7.days

  has_secure_token
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  belongs_to :account
  belongs_to :inviter, class_name: "Membership"

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }
  validate :account_must_take_members, :inviter_must_own_account, :invitee_must_be_new,
    :invitee_must_not_be_invited, on: :create

  scope :pending, -> { where(accepted_at: nil, sent_at: EXPIRES_IN.ago..) }

  before_create { self.sent_at = Time.current }
  after_create_commit :deliver

  # The invitee signs in (or up) by magic link first: the link lives for days and gets
  # forwarded, so it never proves the address or starts a session on its own. Any of the
  # person's verified addresses will do.
  def self.accept(token, user)
    transaction do
      pending.lock.find_by(token: token,
        email_address: user.email_addresses.select(:email_address)
      )&.accept(user)
    end
  end

  def accept(user)
    account.all_memberships.find_or_initialize_by(user: user).rejoin.tap do
      update!(accepted_at: Time.current)
    end
  end

  # The same link goes out again, so an earlier email keeps working, with a fresh expiry.
  def resend
    update!(sent_at: Time.current)
    deliver
  end

  def expires_at
    sent_at + EXPIRES_IN
  end

  def for?(user)
    user.email_addresses.exists?(email_address: email_address)
  end

  private
  def account_must_take_members
    errors.add(:base, "Personal accounts can't have other members") if account.personal?
  end

  def inviter_must_own_account
    unless inviter.account == account && inviter.owner?
      errors.add(:inviter,
        "must be an owner of the account"
      )
    end
  end

  def invitee_must_be_new
    if account.users.with_email_address(email_address).exists?
      errors.add(:email_address, "already belongs to a member")
    end
  end

  def invitee_must_not_be_invited
    if account.invitations.pending.exists?(email_address: email_address)
      errors.add(:email_address, "already has an invitation. Send it again below.")
    end
  end

  def deliver
    Account::InvitationMailer.invite(self).deliver_later
  end
end
