require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Assets must compile without runtime secrets. The release process and server must not.
  if Rails.env.production? && !ENV["SECRET_KEY_BASE_DUMMY"]
    required = %w[
      DATABASE_URL
      SECRET_KEY_BASE
      APP_HOST
      MAILER_FROM
      SMTP_ADDRESS
      SMTP_USERNAME
      SMTP_PASSWORD
      OPENAI_API_KEY
    ]
    missing = required.select { |key| ENV[key].blank? }
    raise "Missing production settings: #{missing.join(', ')}" if missing.any?
    unless ENV.fetch("DATABASE_URL").match?(/\Apostgres(?:ql)?:\/\//)
      raise "DATABASE_URL must be a PostgreSQL URL"
    end
    unless ENV.fetch("APP_HOST").match?(/\A[a-z0-9][a-z0-9.-]*[a-z0-9]\z/i)
      raise "APP_HOST must be a hostname without a scheme, port or path"
    end
  end

  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }
  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.silence_healthcheck_path = "/up"
  config.active_support.report_deprecations = false
  config.cache_store = :solid_cache_store
  config.active_job.queue_adapter = :solid_queue
  config.active_storage.service = :s3
  config.action_mailer.delivery_method = :smtp
  config.action_mailer.raise_delivery_errors = true
  config.action_mailer.smtp_settings = {
    address: ENV["SMTP_ADDRESS"],
    port: ENV.fetch("SMTP_PORT", "587").to_i,
    user_name: ENV["SMTP_USERNAME"],
    password: ENV["SMTP_PASSWORD"],
    authentication: :plain,
    enable_starttls: true
  }
  config.i18n.fallbacks = true
  config.active_record.dump_schema_after_migration = false
  config.active_record.attributes_for_inspect = [ :id ]
  config.hosts = [ ENV.fetch("APP_HOST", "example.invalid") ]
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
