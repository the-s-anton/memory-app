class Membership < ApplicationRecord
  ROLES = { owner: "owner", member: "member" }.freeze

  enum :role, ROLES, default: :member, validate: true

  belongs_to :account
  belongs_to :user

  has_many :tool_invocations, dependent: :delete_all
  has_many :usage_days, class_name: "Account::UsageDay", dependent: :delete_all

  validates :user, uniqueness: { scope: :account }

  # A removed member keeps their row so the memories and changes they wrote stay attributed.
  scope :active, -> { where(removed_at: nil) }

  scope :alphabetically, -> {
    eager_load(:account).order(Account.arel_table[:personal].desc, Account.arel_table[:name])
  }

  def removed?
    removed_at?
  end

  def remove
    account.with_lock do
      if owner? && account.memberships.owner.excluding(self).none?
        errors.add(:base, "An account needs at least one owner")
        false
      else
        update!(removed_at: Time.current)
        revoke_account_connectors
      end
    end
  end

  # Joining again through an invitation brings a removed member back as a plain member.
  def rejoin
    update!(role: :member, removed_at: nil) if new_record? || removed?
    self
  end

  private
  # Connectors made from this account's own URL; rejoining later needs a new one. Person-wide
  # connectors keep the person's own account choice and stop reaching this account by membership.
  def revoke_account_connectors
    [ Doorkeeper::AccessToken, Doorkeeper::AccessGrant ].each do |grants|
      grants.where(resource_owner_id: user_id, account_id: account_id, revoked_at: nil)
        .update_all(revoked_at: Time.current)
    end
  end
end
