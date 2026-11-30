class Account < ApplicationRecord
  PERSONAL_NAME = "Personal"

  normalizes :name, with: ->(name) { name.strip }

  # Memories go first: their creator_id points at a membership.
  has_many :memories, dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships

  validates :name, presence: true

  scope :personal, -> { where(personal: true) }
end
