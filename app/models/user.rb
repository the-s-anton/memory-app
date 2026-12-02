class User < ApplicationRecord
  include Connections, Mergeable

  normalizes :email_address, with: ->(email_address) { email_address.strip.downcase }

  has_many :sessions, dependent: :destroy
  has_many :all_memberships, class_name: "Membership", dependent: :destroy
  has_many :memberships, -> { active }, inverse_of: :user
  has_many :accounts, through: :memberships
  # email_address is the primary one, where notifications go; a foreign key keeps it one of these.
  has_many :email_addresses, class_name: "User::EmailAddress", dependent: :delete_all
  has_many :email_verifications, class_name: "User::EmailVerification", dependent: :delete_all

  # Uniqueness lives in the unique indexes only: a validation query can see a concurrent
  # sign-up's row and raise instead of letting MagicLink#consume find it.
  validates :email_address, presence: true

  scope :with_email_address, ->(email_address) {
    where(id: User::EmailAddress.where(
      email_address: User::EmailAddress.normalize_value_for(:email_address, email_address)
    ).select(:user_id)
         )
  }

  before_create { email_addresses.build(email_address: email_address) }
  after_create :create_personal_account

  def personal_account
    accounts.personal.sole
  end

  def assistant_connected?
    assistant_connected_at.present?
  end

  # Called on the first MCP request from any of this person's assistants. Their onboarding pages
  # are watching, so every account they belong to refreshes to show the connection.
  def connect_assistant(name)
    return if assistant_connected?

    update!(assistant_connected_at: Time.current, assistant_name: name)
    accounts.each(&:refresh_open_pages)
  end

  def build_owned_account(attributes)
    Account.new(attributes).tap { |account| account.memberships.build(user: self, role: :owner) }
  end

  private
  def create_personal_account
    build_owned_account(name: Account::PERSONAL_NAME, personal: true,
      purpose: Account::PERSONAL_PURPOSE
    ).save!
  end
end
