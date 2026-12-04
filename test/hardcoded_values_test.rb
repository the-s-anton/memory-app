require "test_helper"

# Hosts and the brand change per deployment, so application code never spells them out:
# URLs come from route helpers and default_url_options (APP_HOST), external links from
# config/initializers/app_settings.rb, and the brand from config.x.product_name.
class HardcodedValuesTest < ActiveSupport::TestCase
  SOURCES = Rails.root.glob("app/**/*.{rb,erb,ts,tsx,css,js,json}").freeze
  # Public mail providers are data about the world, not hosts this app runs on.
  HOST_DATA = [
    Rails.root.join("app/models/concerns/memory/identifiable.rb"),
    Rails.root.join("app/models/user/email_address.rb")
  ].freeze
  COMMENTS = {
    ".rb" => /\A\s*#/,
    ".erb" => /\A\s*<%#/,
    ".ts" => %r{\A\s*(?://|/?\*)},
    ".tsx" => %r{\A\s*(?://|/?\*|\{/\*)}
  }.freeze
  URL = %r{\bhttps?://\w}
  HOST = /\b[a-z0-9-]+(?:\.[a-z0-9-]+)*\.(?:com|net|org|io|dev|app|ai|xyz|co|me)\b/
  # Ruby and TypeScript names spelled like the brand (Memory::Change, class_name: "Memory").
  CODE_NAME = /
    (?:class|module|<)\s+BRAND\b | is_a\?\(BRAND\) | class_name:\s+"BRAND" |
    \bBRAND(?:::|\.[a-z_])
  /x

  test "application code names no hosts" do
    offenders = lines_matching(SOURCES - HOST_DATA) { |line| line.match?(URL) || line.match?(HOST) }

    assert_empty offenders, "Use route helpers, default_url_options or app_settings.rb instead"
  end

  test "application code takes the brand from config" do
    brand = Rails.configuration.x.product_name
    code_name = Regexp.new(CODE_NAME.source.gsub("BRAND", Regexp.escape(brand)), CODE_NAME.options)
    offenders = lines_matching(SOURCES) do |line|
      line.gsub(code_name, "").match?(/\b#{Regexp.escape(brand)}\b/)
    end

    assert_empty offenders, "Use config.x.product_name (shell.product_name in React)"
  end

  private
  def lines_matching(paths)
    paths.flat_map do |path|
      comment = COMMENTS.fetch(path.extname, /\A\z/)
      File.foreach(path).with_index(1).filter_map do |line, number|
        next if line.match?(comment)

        "#{path.relative_path_from(Rails.root)}:#{number}: #{line.strip}" if yield(line)
      end
    end
  end
end
