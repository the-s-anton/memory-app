class Membership < ApplicationRecord
  ROLES = { owner: "owner", member: "member" }.freeze

  enum :role, ROLES, default: :member, validate: true

  belongs_to :account
  belongs_to :user

  has_many :tool_invocations, dependent: :delete_all
  has_many :usage_days, class_name: "Account::UsageDay", dependent: :delete_all

  validates :user, uniqueness: { scope: :account }

  scope :alphabetically, -> {
    eager_load(:account).order(Account.arel_table[:personal].desc, Account.arel_table[:name])
  }
end
