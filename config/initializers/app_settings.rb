# The brand: change it here and every page, email, guide and MCP server name follows.
Rails.application.config.x.product_name = "Jolts"

# MAILER_FROM names the sending address; the brand is always the sender's name.
Mail::Address.new(ENV.fetch("MAILER_FROM", "noreply@example.com")).tap do |sender|
  sender.display_name = Rails.configuration.x.product_name
  Rails.application.config.action_mailer.default_options = { from: sender.format }
end

Rails.application.config.action_mailer.default_url_options = {
  host: ENV.fetch("APP_HOST", "localhost"),
  port: Rails.env.production? ? nil : ENV.fetch("PORT", "3000"),
  protocol: Rails.env.production? ? "https" : "http"
}

# SITE_HOST serves the public home page on its own host (the bare domain) while APP_HOST
# keeps sign-in, the dashboard and MCP. Unset, the app host serves the home page itself.
Rails.application.config.x.site_host = ENV["SITE_HOST"].presence

# Where people write with questions or deletion requests; the legal pages show it once it's set.
Rails.application.config.x.support_email = ENV["SUPPORT_EMAIL"].presence

# The legal pages. Bump legal_updated_on whenever their substance changes. LEGAL_OPERATOR names
# the person or company that runs the service and GOVERNING_LAW the place whose law governs the
# terms (such as "the State of Delaware, United States"); each is shown once it's set.
# data_location follows fly.toml's primary_region.
Rails.application.config.x.legal_updated_on = Date.new(2026, 12, 4)
Rails.application.config.x.legal_operator = ENV["LEGAL_OPERATOR"].presence
Rails.application.config.x.governing_law = ENV["GOVERNING_LAW"].presence
Rails.application.config.x.data_location = "the United States"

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
  },
  # Listed only where error reports are switched on (config/initializers/sentry.rb).
  (if ENV["SENTRY_DSN"].present?
     {
       name: "Sentry",
       purpose: "Receives error reports (what failed and where in our code), without page text, " \
        "email addresses or IP addresses",
       url: "https://sentry.io/privacy/"
     }
   end)
].compact.freeze

# Where the server looks up the icon of a site a page cites (SiteIcon); readers never call it.
Rails.application.config.x.site_icon_service = "https://www.google.com/s2/favicons"

# Where each assistant adds a connector; the onboarding page and /setup.md link here.
Rails.application.config.x.assistant_links = {
  claude_connectors: "https://claude.ai/customize/connectors",
  claude_settings: "https://claude.ai/settings",
  chatgpt_plugins: "https://chatgpt.com/plugins",
  chatgpt_personalization: "https://chatgpt.com/#settings/Personalization",
  cursor_install: "cursor://anysphere.cursor-deeplink/mcp/install"
}.freeze

# Where the skills library reads its upstream repositories (config/skill_sources.yml): the
# web host for refs and attribution links, and the archive host for each commit's tarball.
Rails.application.config.x.skill_source_hosts = {
  web: "https://github.com",
  archive: "https://codeload.github.com"
}.freeze

# Public skills libraries an assistant can import a SKILL.md from by link (setup.md, skills.md).
Rails.application.config.x.skill_libraries = {
  anthropic: "https://github.com/anthropics/skills",
  openai: "https://github.com/openai/skills"
}.freeze
