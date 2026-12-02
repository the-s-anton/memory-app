# Props for the account's pages: the overview, and the assistant setup (onboarding, settings).
module AccountsHelper
  RECENT_CHANGES = 5

  def overview_props(account)
    changes = account.memory_changes.newest_first.includes(:memory, :version).limit(RECENT_CHANGES)
    {
      stats: {
        pages: account.memories_count,
        sources: account.memory_sources_count,
        merged: account.merged_memories_count,
        maintained_ago: (time_ago(account.memories_maintained_at) if account.memories_maintained_at)
      },
      kind_counts: Memory.kinds.keys.map do |kind|
        {
          kind: kind,
          label: kind.humanize.pluralize,
          count: account.memory_kind_counts.fetch(kind, 0),
          path: account_memories_path(account, kind: kind)
        }
      end,
      activity_days: Memory::Change::ACTIVITY_DAYS,
      daily_counts: daily_count_props(account.memory_changes.daily_counts),
      recent_changes: changes.map { |change| change_props(change) }
    }
  end

  def settings_sections(account)
    [
      { label: "Account", path: account_settings_path(account) },
      { label: "Members", path: account_settings_members_path(account) },
      { label: "Assistants", path: account_settings_assistants_path(account) },
      { label: "Data", path: account_settings_data_path(account) },
      { label: "Profile", path: account_settings_profile_path(account) }
    ]
  end

  # How a person connects an assistant: the starter prompt, each app's one-step command or link,
  # and whether one of their assistants has connected yet.
  def setup_props(account)
    links = Rails.configuration.x.assistant_links
    server = Rails.configuration.x.product_name.parameterize
    user = Current.user
    {
      setup: {
        prompt: render(partial: "assistants/prompt", formats: :text,
          locals: { account: account }
        ).strip,
        product_name: Rails.configuration.x.product_name,
        email_address: user.email_address,
        connected: user.assistant_connected?,
        assistant_name: user.assistant_name,
        mcp_url: mcp_url,
        account_mcp_url: account_mcp_url(account),
        claude_connectors_url: links.fetch(:claude_connectors),
        chatgpt_plugins_url: links.fetch(:chatgpt_plugins),
        cursor_install_url: "#{links.fetch(:cursor_install)}?" + {
          name: server, config: Base64.strict_encode64({ url: mcp_url }.to_json)
        }.to_query,
        claude_code_command: "claude mcp add --transport http #{server} #{mcp_url} --scope user",
        codex_command: "codex mcp add #{server} --url #{mcp_url} && codex mcp login #{server}",
        json_config: JSON.pretty_generate(mcpServers: { server => { url: mcp_url } })
      }
    }
  end
end
