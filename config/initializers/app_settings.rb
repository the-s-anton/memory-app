Rails.application.config.action_mailer.default_options = {
  from: ENV.fetch("MAILER_FROM", "Starter <hello@example.com>")
}
Rails.application.config.action_mailer.default_url_options = {
  host: ENV.fetch("APP_HOST", "localhost"),
  port: Rails.env.production? ? nil : ENV.fetch("PORT", "3000"),
  protocol: Rails.env.production? ? "https" : "http"
}

Rails.application.config.x.product_name = "Memory"

# The model that reorders search candidates by relevance; blank turns reranking off. A small,
# current model with reasoning off keeps the extra step fast. Tests switch it on where they
# stub the provider.
Rails.application.config.x.memory_rerank_model =
  ENV.fetch("MEMORY_RERANK_MODEL", Rails.env.test? ? "" : "gpt-5.4-nano").presence

# Shown on the privacy page. Update it in the same change that adds or swaps a provider.
Rails.application.config.x.subprocessors = [
  {
    name: "OpenAI",
    purpose: "Embeds memory pages, searches for meaning and ranks search results, " \
      "checks each submitted change, " \
      "finds duplicates overnight and answers in-app chat",
    url: "https://openai.com/policies/privacy-policy/"
  },
  {
    name: "Fly.io",
    purpose: "Runs the application and its PostgreSQL database, " \
      "where all of the data above is stored",
    url: "https://fly.io/legal/privacy-policy/"
  }
].freeze
