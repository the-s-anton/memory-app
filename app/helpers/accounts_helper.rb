# Props for the account's own pages: the overview, onboarding, settings and the assistant prompt.
module AccountsHelper
  RECENT_CHANGES = 5

  def overview_props(account)
    changes = account.memory_changes.newest_first.includes(:memory, :version).limit(RECENT_CHANGES)
    prompt_props(account).merge(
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
    )
  end

  # The Copy prompt card: the text an assistant follows to connect, and the connector URLs.
  def prompt_props(account)
    {
      prompt: {
        text: render(partial: "assistants/prompt", formats: :text,
          locals: { account: account }
        ).strip,
        mcp_url: mcp_url,
        account_mcp_url: account_mcp_url(account)
      }
    }
  end
end
