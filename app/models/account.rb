class Account < ApplicationRecord
  PERSONAL_NAME = "Personal"

  normalizes :name, with: ->(name) { name.strip }

  has_many :memberships, dependent: :destroy
  has_many :users, through: :memberships

  validates :name, presence: true

  scope :personal, -> { where(personal: true) }
end
