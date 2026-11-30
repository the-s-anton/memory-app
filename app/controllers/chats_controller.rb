class ChatsController < ApplicationController
  include AccountScoped

  # Chats listed on the chat page, newest first.
  LIST_LIMIT = 50

  rate_limit to: Chat::MESSAGES_PER_MINUTE, within: 1.minute, only: :create, by: -> { Current.user.id }

  def index
    @chats = Current.membership.chats.with_title.recent_first.limit(LIST_LIMIT)
  end

  def create
    if prompt.present?
      chat = MemoryAgent.create!(membership: Current.membership)
      chat.ask_later(prompt)
      Chats::ReplyJob.perform_later(chat.id)

      redirect_to account_chat_path(Current.account, chat)
    else
      @chats = Current.membership.chats.with_title.recent_first.limit(LIST_LIMIT)
      @prompt_error = "Write a message to start a chat."
      render :index, status: :unprocessable_entity
    end
  end

  def show
    @chat = Current.membership.chats.find(params[:id])
    @messages = @chat.transcript
  end

  private
  def prompt
    params.dig(:chat, :prompt).to_s.strip
  end
end
