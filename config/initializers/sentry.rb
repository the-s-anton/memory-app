# Error tracking: exceptions from web requests, jobs and Rails.error reach Sentry when SENTRY_DSN
# is set (production only). Without it nothing is sent. No request bodies, cookies, IPs or user
# emails go along (send_default_pii stays off): memory text never leaves through error reports.
if ENV["SENTRY_DSN"].present?
  Sentry.init do |config|
    config.dsn = ENV.fetch("SENTRY_DSN")
    config.enabled_environments = %w[ production ]
    config.send_default_pii = false
    config.release = ENV["FLY_IMAGE_REF"]
    config.traces_sample_rate = 0
    # Retries that later succeed aren't incidents; Solid Queue's final failure is.
    config.rails.active_job_report_on_retry_error = false
  end
end
