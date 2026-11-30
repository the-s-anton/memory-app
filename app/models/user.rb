class User < ApplicationRecord
  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  has_many :sessions, dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :accounts, through: :memberships

  validates :email_address, presence: true, uniqueness: true

  after_create :create_personal_account

  def personal_account
    accounts.personal.sole
  end

  def build_owned_account(attributes)
    Account.new(attributes).tap { |account| account.memberships.build(user: self, role: :owner) }
  end

  private
  def create_personal_account
    build_owned_account(name: Account::PERSONAL_NAME, personal: true).save!
  end
end
