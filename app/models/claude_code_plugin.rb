# The Claude Code plugin we serve ourselves: one install adds the MCP server and a hook that
# puts the memory rule beside every message, which is what makes Claude Code reach for memory
# (a connector alone mostly goes unused). Claude Code installs it from our marketplace file,
# downloading this archive and checking it against the marketplace's sha256, so the archive is
# built byte for byte the same from the same inputs.
class ClaudeCodePlugin
  # Claude Code updates an installed plugin when this changes: bump it with the plugin's files.
  VERSION = "1.0.0"
  RULE_FILE = "hooks/memory-rule.md"
  # Fixed entry times keep the archive, and so its checksum, stable between requests.
  ENTRY_TIME = Zip::DOSTime.new(2026, 1, 1)

  attr_reader :mcp_url, :homepage

  def initialize(mcp_url:, homepage:)
    @mcp_url, @homepage = mcp_url, homepage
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
        zip.put_next_entry(Zip::Entry.new("", path, time: ENTRY_TIME))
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
        author: owner, homepage: homepage, network: { hosts: [ URI(mcp_url).host ] }
      ),
      ".mcp.json" => json(mcpServers: { name => { type: "http", url: mcp_url } }),
      "hooks/hooks.json" => json(hooks: { UserPromptSubmit: [ { hooks: [ rule_hook ] } ] }),
      RULE_FILE => "#{MemoryAssistantPrompt.turn_rule}\n"
    }
  end

  def rule_hook
    { type: "command", command: %(cat "${CLAUDE_PLUGIN_ROOT}/#{RULE_FILE}"), timeout: 5 }
  end

  def owner
    { name: Rails.configuration.x.product_name, url: homepage }
  end

  def json(object)
    "#{JSON.pretty_generate(object)}\n"
  end
end
