Rails.application.config.action_mailer.default_options = {
  from: ENV.fetch("MAILER_FROM", "Starter <hello@example.com>")
}
Rails.application.config.action_mailer.default_url_options = {
  host: ENV.fetch("APP_HOST", "localhost"),
  port: Rails.env.production? ? nil : ENV.fetch("PORT", "3000"),
  protocol: Rails.env.production? ? "https" : "http"
}

Rails.application.config.x.product_name = "Memory"

# Shown on the privacy page. Update it in the same change that adds or swaps a provider.
Rails.application.config.x.subprocessors = [
  {
    name: "OpenAI",
    purpose: "Embeds memory pages, searches for meaning and ranks search results, " \
      "checks each submitted change, " \
      "and finds duplicates overnight",
    url: "https://openai.com/policies/privacy-policy/"
  },
  {
    name: "Fly.io",
    purpose: "Runs the application and its PostgreSQL database, " \
      "where all of the data above is stored",
    url: "https://fly.io/legal/privacy-policy/"
  },
  {
    name: "Twilio",
    purpose: "Delivers sign-in links and invitations to your email address",
    url: "https://www.twilio.com/en-us/legal/privacy"
  }
].freeze

# Where each assistant adds a connector; the onboarding page and /setup.md link here.
Rails.application.config.x.assistant_links = {
  claude_connectors: "https://claude.ai/customize/connectors",
  chatgpt_plugins: "https://chatgpt.com/plugins",
  cursor_install: "cursor://anysphere.cursor-deeplink/mcp/install"
}.freeze
