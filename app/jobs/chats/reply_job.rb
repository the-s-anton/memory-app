# Answers a chat's saved input through MemoryAgent, so its instructions and tools are restored,
# streaming each chunk to the chat's page. A failed reply leaves `reply_error` on the chat;
# while a retry is still coming it says so instead of asking the person to send again.
class Chats::ReplyJob < ApplicationJob
  RETRYABLE_ERRORS = [
    RubyLLM::RateLimitError,
    RubyLLM::ServiceUnavailableError,
    RubyLLM::ServerError
  ].freeze
  ATTEMPTS = 3
  RETRYING = "The model is busy. Your reply will be retried shortly."

  queue_as :ai

  retry_on(*RETRYABLE_ERRORS, wait: :polynomially_longer, attempts: ATTEMPTS)
  discard_on RubyLLM::BadRequestError

  def perform(chat_id)
    chat = MemoryAgent.find(chat_id)
    chat.complete(&:broadcast)
    retry_job wait: 1.minute if chat.running?
  rescue *RETRYABLE_ERRORS
    announce_retry(chat) if executions < ATTEMPTS
    raise
  end

  private
  def announce_retry(chat)
    chat.update_columns(reply_error: RETRYING)
    chat.broadcast_refresh
  end
end
