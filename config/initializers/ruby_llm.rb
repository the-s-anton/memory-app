RubyLLM.configure do |config|
  config.openai_api_key = ENV.fetch("OPENAI_API_KEY",
    Rails.application.credentials.dig(:openai_api_key)
  )
  config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"]
  config.default_model = ENV["AI_MODEL"] if ENV["AI_MODEL"].present?
  config.max_retries = 0
  config.broadcast_messages = true
  config.context_budget = { per_result: 0.25, per_request: 0.7 }
end
