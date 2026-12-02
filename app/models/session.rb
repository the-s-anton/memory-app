class Session < ApplicationRecord
  belongs_to :user

  # Deleted with the session by the foreign key.
  has_many :email_verifications, class_name: "User::EmailVerification"
end
