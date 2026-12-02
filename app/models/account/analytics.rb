# What an account's analytics show for a period: how memory grew, how assistants used it and how
# well it keeps itself accurate. Everything comes from the daily rollups and counters on pages,
# so a period reads a few dozen rows however large the account or busy its assistants.
class Account::Analytics
  PERIODS = [ 7, 30, 90 ].freeze
  DEFAULT_DAYS = 30
  TOP_PAGES = 5
  OUTCOMES = %i[ saved rejected merged retired forgotten ].freeze

  attr_reader :account, :days

  def initialize(account, days:)
    @account = account
    @days = PERIODS.include?(days) ? days : DEFAULT_DAYS
  end

  def dates
    (Date.current - (days - 1))..Date.current
  end

  # Each day's size. Days without a snapshot (nothing changed) keep the last known size.
  def growth
    @growth ||= begin
      last = Account::MemoryDay::SNAPSHOT_COLUMNS.index_with { |column| before_period&.public_send(column) }
      by_date = memory_days.index_by(&:date)
      dates.map do |date|
        day = by_date[date]
        last = last.merge(day.slice(*last.keys).compact.symbolize_keys) if day
        { date:, **last }
      end
    end
  end

  def current
    growth.last
  end

  def pages_added
    current[:pages].to_i - before_period&.pages.to_i
  end

  def usage_by_day
    by_date = usage_days.group_by(&:date)
    dates.map { |date| { date:, **usage_totals(by_date.fetch(date, [])) } }
  end

  def usage
    @usage ||= usage_totals(usage_days)
  end

  # The share of searches that found at least one page, or nil before any search.
  def hit_rate
    searches = usage[:searches]
    ((searches - usage[:missed_searches]) * 100.0 / searches).round unless searches.zero?
  end

  def by_assistant
    usage_days.group_by(&:assistant).map do |assistant, rows|
      { name: assistant, **usage_totals(rows) }
    end
      .sort_by { |row| -row.values_at(:searches, :reads, :saves).sum }
  end

  # Every current member of a shared account, and anyone removed since who was active in the
  # period, with what their assistants did, busiest first.
  def by_member
    rows = usage_days.group_by(&:membership_id)
    members = account.all_memberships.active.or(account.all_memberships.where(id: rows.keys))
    members.includes(:user).map do |membership|
      { membership:, **usage_totals(rows.fetch(membership.id, [])) }
    end.sort_by do |row| [
      -row.values_at(:searches, :reads, :saves).sum,
      row[:membership].user.email_address
    ]
    end
  end

  def top_pages
    account.memories.active.most_read.limit(TOP_PAGES)
  end

  def outcomes
    OUTCOMES.index_with { |outcome| memory_days.sum(&outcome) }
  end

  def outcomes_by_day
    by_date = memory_days.index_by(&:date)
    dates.map do |date|
      { date:, **OUTCOMES.index_with { |outcome| by_date[date]&.public_send(outcome).to_i } }
    end
  end

  # The share of saves memory kept, or nil before any save settled.
  def kept_rate
    settled = outcomes[:saved] + outcomes[:rejected]
    (outcomes[:saved] * 100.0 / settled).round unless settled.zero?
  end

  # Rejections by the group people see, most common first.
  def rejection_groups
    memory_days.flat_map { |day| day.rejections.to_a }
      .each_with_object(Hash.new(0)) do |(rule, count), groups|
        groups[Account::MemoryDay.rejection_group(rule)] += count
      end.sort_by { |_, count| -count }.to_h
  end

  private
  def memory_days
    @memory_days ||= account.memory_days.where(date: dates).chronologically.to_a
  end

  def before_period
    return @before_period if defined?(@before_period)

    @before_period = account.memory_days.where(date: ...dates.first).where.not(pages: nil)
      .order(date: :desc).first
  end

  def usage_days
    @usage_days ||= account.usage_days.where(date: dates).to_a
  end

  def usage_totals(rows)
    Account::UsageDay::COUNTERS.index_with { |counter| rows.sum(&counter) }
  end
end
