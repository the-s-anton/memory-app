class Account < ApplicationRecord
  PERSONAL_NAME = "Personal"

  normalizes :name, with: ->(name) { name.strip }

  # Memories and changes go first: they point at memberships.
  has_many :memories, dependent: :destroy
  has_many :memory_changes, class_name: "Memory::Change", dependent: :delete_all
  has_many :memory_pair_decisions, class_name: "Memory::PairDecision", dependent: :delete_all
  has_many :tool_invocations, dependent: :delete_all
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships

  validates :name, presence: true

  scope :personal, -> { where(personal: true) }
end
