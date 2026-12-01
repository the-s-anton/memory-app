# Scores how well each search candidate's best passage answers the query.
class MemoryRerankerAgent < ApplicationAgent
  inputs :request_timeout

  schema MemoryRerankSchema
  # Scoring passages needs no deliberation; reasoning would only add latency.
  thinking effort: :none
  context -> { RubyLLM.context { |config| config.request_timeout = request_timeout } }
end
