# Decides whether two pages are about the same subject and, when they are, writes the one page.
class MemoryMergerAgent < ApplicationAgent
  inputs :request_timeout

  cached_instructions

  schema MemoryMergeSchema
  context -> { RubyLLM.context { |config| config.request_timeout = request_timeout } }
end
