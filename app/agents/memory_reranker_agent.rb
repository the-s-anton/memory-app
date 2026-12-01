# Scores how well each search candidate's best passage answers the query.
class MemoryRerankerAgent < ApplicationAgent
  inputs :request_timeout

  schema MemoryRerankSchema
  context -> { RubyLLM.context { |config| config.request_timeout = request_timeout } }
end
