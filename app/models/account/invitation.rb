class Account::Invitation < ApplicationRecord
  EXPIRES_IN = 7.days

  has_secure_token
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  belongs_to :account
  belongs_to :inviter, class_name: "Membership"

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }
  validate :account_must_take_members, :inviter_must_own_account, :invitee_must_be_new, on: :create

  scope :pending, -> { where(accepted_at: nil, created_at: EXPIRES_IN.ago..) }

  after_create_commit :deliver

  # The invitee signs in (or up) by magic link first: the link lives for days and gets
  # forwarded, so it never proves the address or starts a session on its own.
  def self.accept(token, user)
    transaction do
      pending.lock.find_by(token: token, email_address: user.email_address)&.accept(user)
    end
  end

  def accept(user)
    account.memberships.find_or_create_by!(user: user).tap do
      update!(accepted_at: Time.current)
    end
  end

  def for?(user)
    user.email_address == email_address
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
    if account.users.exists?(email_address: email_address)
      errors.add(:email_address, "already belongs to a member")
    end
  end

  def deliver
    Account::InvitationMailer.invite(self).deliver_later
  end
end
