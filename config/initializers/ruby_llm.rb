# Model choices, all in this file. The writer and merger use RubyLLM's default model,
# which moves to a current one when the gem is upgraded; AI_MODEL pins another. Ai::Models::
# RefreshJob refreshes the model registry daily, so a newly released model can be named here.
# Prompt caching is set on ApplicationAgent; query embeddings and reranker scores are cached
# in Rails.cache by Memory.query_vector and Memory::Search::Reranker.
RubyLLM.configure do |config|
  config.openai_api_key = ENV.fetch("OPENAI_API_KEY",
    Rails.application.credentials.dig(:openai_api_key)
  )
  config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"]
  config.default_model = ENV["AI_MODEL"] if ENV["AI_MODEL"].present?
  config.max_retries = 0
  # Keep-alive connections, shared by every thread: calls after the first skip the TCP and TLS
  # handshake. Calls share a pool only when their timeouts match, so callers pass whole seconds.
  config.faraday_adapter = :net_http_persistent
  # An unreachable provider fails fast instead of holding a search for its whole timeout.
  config.connect_timeout = 2
end

# The model that reorders search candidates by relevance; blank turns reranking off. The
# cheapest current tier with reasoning off keeps the extra step fast; measure a change with
# test/evals/retrieval_eval.rb. Tests switch it on where they stub the provider.
Rails.application.config.x.memory_rerank_model =
  ENV.fetch("MEMORY_RERANK_MODEL", Rails.env.test? ? "" : "gpt-6-luna").presence
