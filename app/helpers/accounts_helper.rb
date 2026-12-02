# Props for the account's pages: the overview, and the assistant setup (onboarding, settings).
module AccountsHelper
  RECENT_CHANGES = 6
  RECENT_PAGES = 6
  # Home's numbers cover the last week; Analytics has the longer periods.
  HOME_DAYS = 7

  # The homepage, a dashboard: this week's key numbers with a daily trend, what changed lately
  # and the pages touched last. Each links on to its full list once.
  def overview_props(account)
    changes = account.memory_changes.newest_first.includes(:memory, :version).limit(RECENT_CHANGES)
    pages = account.memories.active.recently_updated.limit(RECENT_PAGES)
    week = Account::Analytics.new(account, days: HOME_DAYS)
    {
      stats: {
        pages: account.memories_count,
        maintained_ago: (time_ago(account.memories_maintained_at) if account.memories_maintained_at)
      },
      tiles: home_tiles(account, week),
      days: week.dates.map { |date| l(date, format: :short) },
      recent_changes: changes.map { |change| change_props(change) },
      recent_pages: pages.map { |memory| memory_item_props(memory) }
    }
  end

  def home_tiles(account, week)
    outcomes = week.outcomes_by_day
    searches = week.usage_by_day.pluck(:searches)
    [
      {
        key: "pages",
        label: "Pages",
        value: account.memories_count,
        note: "#{week.pages_added.positive? ? "+" : ""}#{week.pages_added} this week",
        tip: "Every page in memory now, and how many were added in the last 7 days.",
        series: week.growth.map { |day| day[:pages].to_i }
      },
      {
        key: "saves",
        label: "Saves",
        value: outcomes.sum { |day| day[:saved] },
        tip: "What your assistants saved to memory in the last 7 days.",
        series: outcomes.pluck(:saved)
      },
      {
        key: "searches",
        label: "Searches",
        value: searches.sum,
        tip: "How often your assistants looked something up in memory in the last 7 days.",
        series: searches
      },
      {
        key: "turned_away",
        label: "Turned away",
        value: outcomes.sum { |day| day[:rejected] },
        tip: "Saves memory refused in the last 7 days because they broke a rule, such as a " \
          "password or a passing remark. Refusing them keeps memory right.",
        series: outcomes.pluck(:rejected)
      }
    ]
  end

  # What the current account is for, and where its owner changes it in Settings (nil for other
  # members).
  def purpose_props
    account = Current.account
    {
      value: account.purpose,
      limit: Account::PURPOSE_LENGTH_LIMIT,
      update_path: (account_purpose_path(account) if Current.membership.owner?)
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
  # the standing instructions that keep memory on, and whether an assistant has connected yet.
  def setup_props(account)
    links = Rails.configuration.x.assistant_links
    server = Rails.configuration.x.product_name.parameterize
    user = Current.user
    {
      setup: {
        prompt: render(partial: "assistants/prompt", formats: :text).strip,
        product_name: Rails.configuration.x.product_name,
        email_address: user.email_address,
        connected: user.assistant_connected?,
        assistant_name: user.assistant_name,
        mcp_url: mcp_url,
        account_mcp_url: account_mcp_url(account),
        standing_instructions: render(partial: "assistants/standing_instructions",
          formats: :text
        ).strip,
        claude_connectors_url: links.fetch(:claude_connectors),
        claude_settings_url: links.fetch(:claude_settings),
        chatgpt_plugins_url: links.fetch(:chatgpt_plugins),
        chatgpt_personalization_url: links.fetch(:chatgpt_personalization),
        cursor_install_url: "#{links.fetch(:cursor_install)}?" + {
          name: server, config: Base64.strict_encode64({ url: mcp_url }.to_json)
        }.to_query,
        claude_code_command: "claude plugin marketplace add #{claude_code_marketplace_url} && " \
          "claude plugin install #{server}@#{server}",
        codex_command: "codex mcp add #{server} --url #{mcp_url} && codex mcp login #{server}",
        json_config: JSON.pretty_generate(mcpServers: { server => { url: mcp_url } })
      }
    }
  end
end
