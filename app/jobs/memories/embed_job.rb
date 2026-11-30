class Memories::EmbedJob < ApplicationJob
  queue_as :ai

  retry_on RubyLLM::RateLimitError, RubyLLM::ServiceUnavailableError,
    RubyLLM::ServerError, wait: :polynomially_longer, attempts: 3
  discard_on ActiveJob::DeserializationError

  def perform(memory)
    memory.embed
  end
end
