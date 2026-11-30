Rails.application.config.action_mailer.default_options = {
  from: ENV.fetch("MAILER_FROM", "Starter <hello@example.com>")
}
Rails.application.config.action_mailer.default_url_options = {
  host: ENV.fetch("APP_HOST", "localhost"),
  port: Rails.env.production? ? nil : ENV.fetch("PORT", "3000"),
  protocol: Rails.env.production? ? "https" : "http"
}

Rails.application.config.x.product_name = "Memory"
