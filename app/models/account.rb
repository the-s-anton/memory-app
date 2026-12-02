class Account < ApplicationRecord
  include Deletable, Exportable, MemoryCounts

  PERSONAL_NAME = "Personal"

  normalizes :name, with: ->(name) { name.strip }

  # Memories and changes go first: they point at memberships.
  has_many :memories, dependent: :destroy
  has_many :memory_changes, class_name: "Memory::Change", dependent: :delete_all
  has_many :memory_pair_decisions, class_name: "Memory::PairDecision", dependent: :delete_all
  has_many :skills, dependent: :delete_all
  has_many :tool_invocations, dependent: :delete_all
  has_many :usage_days, dependent: :delete_all
  has_many :memory_days, dependent: :delete_all
  has_many :invitations, dependent: :delete_all
  has_many :all_memberships, class_name: "Membership", dependent: :destroy
  has_many :memberships, -> { active }, inverse_of: :account
  has_many :users, through: :memberships

  validates :name, presence: true

  scope :personal, -> { where(personal: true) }

  # Nothing saved here yet, by assistants or people.
  def unused?
    !memories.exists? && !skills.exists?
  end

  def onboarded?
    onboarded_at.present?
  end

  # Called as the first page is created; the overview then shows the dashboard, not onboarding.
  def onboard
    update!(onboarded_at: Time.current) unless onboarded?
  end

  # Every open page of this account refreshes in place (Turbo morph) when its memory changes.
  # Broadcasts within a moment of each other are debounced into one.
  def refresh_open_pages
    broadcast_refresh_later_to self, :memory
  end
end
