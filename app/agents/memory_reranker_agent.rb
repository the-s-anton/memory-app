# Scores how well each search candidate's best passage answers the query.
class MemoryRerankerAgent < ApplicationAgent
  # One small integer per passage; anything longer is a runaway answer.
  MAX_OUTPUT_TOKENS = 512

  inputs :request_timeout

  cached_instructions

  schema MemoryRerankSchema
  # Scoring passages needs no deliberation; reasoning would only add latency.
  thinking effort: :none
  max_output_tokens MAX_OUTPUT_TOKENS
  context -> { RubyLLM.context { |config| config.request_timeout = request_timeout } }
end
