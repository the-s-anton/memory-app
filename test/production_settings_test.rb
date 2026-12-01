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
    "SMTP_ADDRESS" => "smtp.example.com",
    "SMTP_USERNAME" => "example",
    "SMTP_PASSWORD" => "not-a-real-password",
    "OPENAI_API_KEY" => "not-a-real-key"
  }.freeze

  def boot(overrides)
    Open3.capture2e(SETTINGS.merge(overrides), RbConfig.ruby,
      File.join(ROOT, "bin/rails"), "runner", "puts 'Settings accepted'", chdir: ROOT
    )
  end

  def test_missing_settings_fail_without_printing_secret_values
    output, status = boot("SMTP_ADDRESS" => nil)
    refute status.success?
    assert_includes output, "Missing production settings: SMTP_ADDRESS"
    refute_includes output, SETTINGS.fetch("SMTP_PASSWORD")
  end

  def test_missing_llm_key_fails_because_every_write_embeds_and_verifies
    output, status = boot("OPENAI_API_KEY" => nil)
    refute status.success?
    assert_includes output, "Missing production settings: OPENAI_API_KEY"
    refute_includes output, SETTINGS.fetch("SMTP_PASSWORD")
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
