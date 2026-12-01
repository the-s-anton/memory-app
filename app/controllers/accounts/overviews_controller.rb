class Accounts::OverviewsController < ApplicationController
  include AccountScoped

  RECENT_CHANGES = 8

  def show
    # Until the first page arrives there is nothing to show; the page refreshes live when it does.
    return render :onboarding unless Current.account.onboarded?

    memories = Current.account.memories
    @kind_counts = memories.active.group(:kind).count
    @merge_count = memories.merged.count
    @source_count = Current.account.memory_changes.applied.with_source.distinct.count(:source_url)
    @daily_counts = Current.account.memory_changes.daily_counts
    @recent_changes = Current.account.memory_changes.newest_first.includes(:memory, :version)
      .limit(RECENT_CHANGES)
  end
end
