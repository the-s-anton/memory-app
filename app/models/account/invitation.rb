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

  def self.accept(token)
    transaction do
      pending.lock.find_by(token: token)&.accept
    end
  end

  # Signs up the invitee on first use, like MagicLink#consume: the link proves the address.
  def accept
    User.find_or_create_by!(email_address: email_address).tap do |user|
      account.memberships.find_or_create_by!(user: user)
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
