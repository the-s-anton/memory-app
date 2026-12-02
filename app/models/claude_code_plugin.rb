# The Claude Code plugin we serve ourselves: one install adds the MCP server and a hook that
# puts the memory rule beside every message, which is what makes Claude Code reach for memory
# (a connector alone mostly goes unused). Claude Code installs it from our marketplace file,
# downloading this archive and checking it against the marketplace's sha256, so the archive is
# built byte for byte the same from the same inputs.
class ClaudeCodePlugin
  # Claude Code updates an installed plugin when this changes: bump it with the plugin's files.
  VERSION = "1.0.2"
  RULE_FILE = "hooks/memory-rule.md"
  # The brand mark Anthropic's plugin directory lists the plugin with; Claude Code ignores it.
  ICON_FILE = "icon.png"
  ICON_SOURCE = Rails.root.join("app/javascript/images/icon.png")
  # The plugin's own files are configuration anyone may reuse; the service has its own terms.
  LICENSE = "MIT"
  # Fixed entry times keep the archive, and so its checksum, stable between requests.
  ENTRY_TIME = Zip::DOSTime.new(2026, 1, 1)

  attr_reader :mcp_url, :homepage, :privacy_policy_url, :marketplace_url

  def initialize(mcp_url:, homepage:, privacy_policy_url:, marketplace_url:)
    @mcp_url, @homepage, @privacy_policy_url, @marketplace_url =
      mcp_url, homepage, privacy_policy_url, marketplace_url
  end

  def name
    Rails.configuration.x.product_name.parameterize
  end

  def description
    "#{Rails.configuration.x.product_name}: shared memory that Claude Code searches before " \
      "answering and saves durable facts to."
  end

  def marketplace(archive_url:)
    {
      name: name,
      owner: owner,
      plugins: [
        {
          name: name,
          description: description,
          source: { source: "archive", url: archive_url, sha256: sha256 }
        }
      ]
    }
  end

  def archive
    @archive ||= Zip::OutputStream.write_buffer(StringIO.new) do |zip|
      files.sort.each do |path, content|
        zip.put_next_entry(Zip::Entry.new("", path, time: ENTRY_TIME, size: content.bytesize))
        zip.write(content)
      end
    end.string
  end

  def sha256
    Digest::SHA256.hexdigest(archive)
  end

  private
  def files
    {
      ".claude-plugin/plugin.json" => json(name: name, version: VERSION, description: description,
        author: owner, homepage: homepage, license: LICENSE, privacyPolicyUrl: privacy_policy_url,
        icon: "./#{ICON_FILE}",
        network: { hosts: [ URI(mcp_url).host ] }
      ),
      "README.md" => readme,
      ICON_FILE => ICON_SOURCE.binread,
      ".mcp.json" => json(mcpServers: { name => { type: "http", url: mcp_url } }),
      "hooks/hooks.json" => json(hooks: { UserPromptSubmit: [ { hooks: [ rule_hook ] } ] }),
      RULE_FILE => "#{MemoryAssistantPrompt.turn_rule}\n"
    }
  end

  def rule_hook
    { type: "command", command: %(cat "${CLAUDE_PLUGIN_ROOT}/#{RULE_FILE}"), timeout: 5 }
  end

  def readme
    product = Rails.configuration.x.product_name
    <<~MARKDOWN
      # #{product} for Claude Code

      #{product} is shared Markdown memory for you and your teams. This plugin connects Claude
      Code to it and adds one hook: before every message you send, it reminds Claude to search
      #{product} for the people, projects and decisions the message touches, and to save the
      durable facts you state or confirm.

      Install it in your terminal:

      ```sh
      claude plugin marketplace add #{marketplace_url}
      claude plugin install #{name}@#{name}
      ```

      Then run `/mcp`, pick `#{name}` and sign in with your email. There is no API
      key. The hook prints a fixed line of text and reads nothing on your computer.

      - Connector: #{mcp_url}
      - Website: #{homepage}
      - Privacy: #{privacy_policy_url}
    MARKDOWN
  end

  def owner
    { name: Rails.configuration.x.product_name, url: homepage }
  end

  def json(object)
    "#{JSON.pretty_generate(object)}\n"
  end
end
