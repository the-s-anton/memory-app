require "minitest/autorun"
require "open3"
require "rbconfig"

class ProductionSettingsTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  SETTINGS = {
    "RAILS_ENV" => "production",
    "SECRET_KEY_BASE_DUMMY" => nil,
    "DATABASE_URL" => "postgresql://localhost/starter_config_test",
    "SECRET_KEY_BASE" => "f" * 128,
    "APP_HOST" => "starter.example.com",
    "MAILER_FROM" => "Starter <hello@example.com>",
    "TWILIO_API_KEY_SID" => "SKexample",
    "TWILIO_API_KEY_SECRET" => "not-a-real-secret",
    "OPENAI_API_KEY" => "not-a-real-key"
  }.freeze

  # Loading the mailer applies config.action_mailer, as a booting server does.
  BOOT_CHECK = "ActionMailer::Base.delivery_method; puts 'Settings accepted'"

  def boot(overrides)
    Open3.capture2e(SETTINGS.merge(overrides), RbConfig.ruby,
      File.join(ROOT, "bin/rails"), "runner", BOOT_CHECK, chdir: ROOT
    )
  end

  def test_missing_settings_fail_without_printing_secret_values
    output, status = boot("TWILIO_API_KEY_SID" => nil)
    refute status.success?
    assert_includes output, "Missing production settings: TWILIO_API_KEY_SID"
    refute_includes output, SETTINGS.fetch("TWILIO_API_KEY_SECRET")
  end

  def test_missing_llm_key_fails_because_every_write_embeds_and_verifies
    output, status = boot("OPENAI_API_KEY" => nil)
    refute status.success?
    assert_includes output, "Missing production settings: OPENAI_API_KEY"
    refute_includes output, SETTINGS.fetch("TWILIO_API_KEY_SECRET")
  end

  def test_complete_settings_boot_with_the_mailer_loaded
    output, status = boot({})
    assert status.success?, output
    assert_includes output, "Settings accepted"
  end

  def test_non_postgres_database_is_rejected
    output, status = boot("DATABASE_URL" => "sqlite3:///tmp/wrong.sqlite3")
    refute status.success?
    assert_includes output, "DATABASE_URL must be a PostgreSQL URL"
  end

  def test_host_cannot_inject_a_url_path
    output, status = boot("APP_HOST" => "https://example.com/untrusted")
    refute status.success?
    assert_includes output, "APP_HOST must be a hostname"
  end
end
