class Chats::MessagesController < ApplicationController
  include AccountScoped

  rate_limit to: Chat::MESSAGES_PER_MINUTE, within: 1.minute, by: -> { Current.user.id }

  before_action :set_chat

  def create
    if content.present?
      @chat.ask_later(content)
      Chats::ReplyJob.perform_later(@chat.id)

      redirect_to account_chat_path(Current.account, @chat)
    else
      @messages = @chat.transcript
      @content_error = "Write a message to send."
      render "chats/show", status: :unprocessable_entity
    end
  end

  private
  def set_chat
    @chat = Current.membership.chats.find(params[:chat_id])
  end

  def content
    params.dig(:message, :content).to_s.strip
  end
end
