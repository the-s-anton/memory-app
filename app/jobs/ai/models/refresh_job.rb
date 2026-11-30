class Ai::Models::RefreshJob < ApplicationJob
  queue_as :ai

  def perform
    RubyLLM.models.refresh
  end
end
