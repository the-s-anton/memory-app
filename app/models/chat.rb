# One person's conversation with the memory agent inside one account. Chats are private to
# their membership; the account comes from it.
class Chat < ApplicationRecord
  # Messages one person may send per minute; each one costs a model call.
  MESSAGES_PER_MINUTE = 20

  acts_as_chat

  belongs_to :membership
  belongs_to :account, default: -> { membership.account }

  scope :recent_first, -> { order(updated_at: :desc) }
  # Loads each chat's #title with the chats, for lists.
  scope :with_title, -> { select(arel_table[Arel.star], first_prompt.arel.as("title")) }

  # Each chat's first prompt, as a subquery correlated with the chats being loaded.
  def self.first_prompt
    Message.where(Message.arel_table[:chat_id].eq(arel_table[:id])).prompts.limit(1)
      .select(:content)
  end

  # Every message in order, with what the page needs to show tool calls and their results.
  def transcript
    messages.includes(:ruby_llm_tool_calls).order(:created_at).to_a.tap do |transcript|
      ActiveRecord::Associations::Preloader.new(associations: :ruby_llm_parent_tool_call,
        records: transcript.select { |message| message.role == "tool" }
      ).call
    end
  end

  # The first thing the person asked, as the chat's name in lists.
  def title
    prompt = has_attribute?(:title) ? self[:title] : messages.prompts.pick(:content)
    prompt.to_s.squish
  end
end
