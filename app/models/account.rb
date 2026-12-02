class Account < ApplicationRecord
  include Deletable, Exportable, MemoryCounts

  PERSONAL_NAME = "Personal"
  # What a new personal account is for until its person says otherwise in Settings.
  PERSONAL_PURPOSE = "My work, the people I know, my goals, my preferences and how I like to work"
  # Every connection's instructions carry each account's purpose, so it stays a sentence or two.
  PURPOSE_LENGTH_LIMIT = 280

  normalizes :name, with: ->(name) { name.strip }
  normalizes :purpose, with: ->(purpose) { purpose.squish }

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
  validates :purpose, length: { maximum: PURPOSE_LENGTH_LIMIT }

  scope :personal, -> { where(personal: true) }

  # How an assistant's instructions name this account: who reads it and what it's for, so the
  # assistant saves each fact where it belongs.
  def assistant_label
    audience = personal? ? "personal: only this person" : "shared with its members"
    [ "#{name} (#{audience})", purpose.presence ].compact.join(": ")
  end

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
