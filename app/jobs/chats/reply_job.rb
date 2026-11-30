# Answers a chat's saved input through MemoryAgent, so its instructions and tools are restored,
# streaming each chunk to the chat's page. A failed reply leaves `reply_error` on the chat.
class Chats::ReplyJob < ApplicationJob
  queue_as :ai

  retry_on RubyLLM::RateLimitError, RubyLLM::ServiceUnavailableError,
    RubyLLM::ServerError, wait: :polynomially_longer, attempts: 3
  discard_on RubyLLM::BadRequestError

  def perform(chat_id)
    chat = MemoryAgent.find(chat_id)
    chat.complete(&:broadcast)
    retry_job wait: 1.minute if chat.running?
  end
end
