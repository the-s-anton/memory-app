class Membership < ApplicationRecord
  ROLES = { owner: "owner", member: "member" }.freeze

  enum :role, ROLES, default: :member, validate: true

  belongs_to :account
  belongs_to :user

  validates :user, uniqueness: { scope: :account }

  scope :alphabetically, -> {
    eager_load(:account).order(Account.arel_table[:personal].desc, Account.arel_table[:name])
  }
end
