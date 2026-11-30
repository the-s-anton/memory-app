class Message < ApplicationRecord
  # Touching the chat keeps "Recent chats" ordered by the latest message.
  acts_as_message touch_chat: true

  # What the person said, oldest first.
  scope :prompts, -> { where(role: "user").order(:created_at) }
end
