class Chats::ReplyJob < ApplicationJob
  queue_as :ai

  retry_on RubyLLM::RateLimitError, RubyLLM::ServiceUnavailableError,
    RubyLLM::ServerError, wait: :polynomially_longer, attempts: 3

  def perform(chat_id)
    chat = Chat.find(chat_id)
    chat.complete
    retry_job wait: 1.minute if chat.running?
  end
end
