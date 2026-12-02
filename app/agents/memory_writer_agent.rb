# Decides how one submission changes memory: create, append, edit or reject.
class MemoryWriterAgent < ApplicationAgent
  inputs :request_timeout

  cached_instructions

  schema MemoryChangeSchema
  context -> { RubyLLM.context { |config| config.request_timeout = request_timeout } }
end
