module AnalyticsHelper
  REJECTION_LABELS = {
    "secret" => "Looked like a password or key",
    "no_source" => "Didn't say where it came from",
    "declined" => "Not a lasting fact",
    "unsure" => "Unclear which page it belongs to",
    "too_long" => "Too long for one page",
    "busy" => "Couldn't be checked in time",
    "format" => "Wasn't written in the page format"
  }.freeze

  def analytics_props(analytics)
    account = analytics.account
    current = analytics.current
    usage = analytics.usage
    {
      days: analytics.days,
      periods: Account::Analytics::PERIODS.map do |days|
        {
          value: days.to_s,
          label: "#{days} days",
          path: account_analytics_path(account, days:),
          current: days == analytics.days
        }
      end,
      stats: {
        pages: current[:pages].to_i,
        pages_added: analytics.pages_added,
        facts: current[:facts].to_i,
        lookups: usage[:searches] + usage[:reads],
        hit_rate: analytics.hit_rate
      },
      growth: analytics.growth.map do |day|
        {
          date: day[:date].iso8601,
          label: l(day[:date], format: :short),
          pages: day[:pages],
          facts: day[:facts]
        }
      end,
      usage: analytics.usage_by_day.map do |day|
        {
          date: day[:date].iso8601,
          label: l(day[:date], format: :short),
          **day.slice(:searches, :reads, :saves)
        }
      end,
      usage_totals: usage,
      assistants: analytics.by_assistant.map { |row| row.slice(:name, :searches, :reads, :saves) },
      members: (unless account.personal?
                  analytics.by_member.map do |row|
                    {
                      id: row[:membership].id,
                      name: row[:membership].user.email_address,
                      **row.slice(:searches, :reads, :saves)
                    }
                  end
                end),
      top_pages: analytics.top_pages.map do |memory|
        memory_link_props(memory).merge(id: memory.id, kind_label: memory.kind.humanize,
          reads: memory.reads_count, last_read_ago: time_ago(memory.last_read_at)
        )
      end,
      accuracy: {
        **analytics.outcomes.slice(:saved, :rejected),
        kept_rate: analytics.kept_rate,
        reasons: analytics.rejection_groups.map do |group, count|
          { key: group, label: REJECTION_LABELS.fetch(group), count: }
        end,
        facts: current[:facts].to_i,
        linked_facts: current[:linked_facts].to_i,
        superseded_facts: current[:superseded_facts].to_i,
        stale_pages: current[:stale_pages].to_i,
        stale_after_days: Memory::STALE_AFTER.in_days.to_i,
        changes_path: account_changes_path(account, status: "rejected")
      },
      upkeep: {
        **analytics.outcomes.slice(:merged, :retired, :forgotten),
        maintained_ago:
          (time_ago(account.memories_maintained_at) if account.memories_maintained_at?),
        changes_path: account_changes_path(account, origin: "maintenance")
      }
    }
  end
end
