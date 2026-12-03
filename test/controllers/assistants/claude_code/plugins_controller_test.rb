require "test_helper"

class Assistants::ClaudeCode::PluginsControllerTest < ActionDispatch::IntegrationTest
  test "Claude Code installs the plugin from our marketplace, checked against its archive" do
    get claude_code_marketplace_url

    assert_response :success
    marketplace = response.parsed_body
    plugin = marketplace.fetch("plugins").sole
    assert_equal slug, marketplace.fetch("name")
    assert_equal({
      "source" => "archive",
      "url" => claude_code_plugin_url,
      "sha256" => plugin.dig("source", "sha256")
    }, plugin.fetch("source")
                )

    get claude_code_plugin_url

    assert_response :success
    assert_equal "application/zip", response.media_type
    assert_equal plugin.dig("source", "sha256"), Digest::SHA256.hexdigest(response.body)
  end

  test "the plugin connects the server and puts the memory rule beside every message" do
    get claude_code_plugin_url

    files = unzip(response.body)
    assert_equal slug, JSON.parse(files.fetch(".claude-plugin/plugin.json")).fetch("name")
    assert_equal({ "type" => "http", "url" => mcp_url },
      JSON.parse(files.fetch(".mcp.json")).dig("mcpServers", slug)
    )

    hook = JSON.parse(files.fetch("hooks/hooks.json"))
      .dig("hooks", "UserPromptSubmit").sole.fetch("hooks").sole
    assert_equal "command", hook.fetch("type")
    rule_file = hook.fetch("command")[%r{\$\{CLAUDE_PLUGIN_ROOT\}/(\S+?)"?\z}, 1]
    assert_equal MemoryAssistantPrompt.turn_rule, files.fetch(rule_file).strip
  end

  test "the plugin carries what Anthropic's plugin directory requires to list it" do
    get claude_code_plugin_url

    files = unzip(response.body)
    manifest = JSON.parse(files.fetch(".claude-plugin/plugin.json"))
    assert_equal privacy_policy_url, manifest.fetch("privacyPolicyUrl")
    assert manifest.fetch("license").present?
    assert_operator files.fetch("README.md").split.size, :>=, 40
    icon = files.fetch(manifest.fetch("icon").delete_prefix("./"))
    assert icon.start_with?("\x89PNG".b), "the directory lists the plugin with a PNG icon"
  end

  test "each file's local header states its real sizes, or Claude Code refuses it as a zip bomb" do
    get claude_code_plugin_url

    bytes = response.body
    offsets = bytes.enum_for(:scan, "PK\x03\x04".b).map { Regexp.last_match.begin(0) }
    assert_not_empty offsets
    offsets.each do |offset|
      compressed, size = bytes.byteslice(offset + 18, 8).unpack("VV")
      assert_operator compressed, :<, 0xFFFFFFFF
      assert_operator size.fdiv(compressed), :<, 50
    end
  end

  test "the archive is the same bytes on every request, so its checksum holds" do
    get claude_code_plugin_url
    first = response.body
    travel 1.day
    get claude_code_plugin_url

    assert_equal first, response.body
  end

  private
  def slug = Rails.configuration.x.product_name.parameterize

  def unzip(bytes)
    Zip::File.open_buffer(StringIO.new(bytes)).entries.select(&:file?)
      .to_h { |entry| [ entry.name, entry.get_input_stream.read ] }
  end
end
