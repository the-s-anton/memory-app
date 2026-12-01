class Accounts::MaintenancesController < ApplicationController
  include AccountScoped

  PAGE_SIZE = 25

  def show
    account = Current.account
    merges_pagy, merged = pagy(account.memories.merged.includes(:merged_into).recently_updated,
      limit: PAGE_SIZE, page_key: "merges_page", count: account.merged_memories_count
    )
    decisions_pagy, decisions = pagy(
      account.memory_pair_decisions.includes(:memory, :other_memory)
        .order(updated_at: :desc, id: :desc),
      limit: PAGE_SIZE, page_key: "decisions_page"
    )

    maintained_at = account.memories_maintained_at
    render inertia: "accounts/maintenance", props: {
      maintained_ago: (helpers.time_ago(maintained_at) if maintained_at),
      changes_path: account_changes_path(account, origin: "maintenance"),
      merges: merged.map do |memory|
        {
          id: memory.id,
          memory: helpers.memory_link_props(memory),
          survivor: helpers.memory_link_props(memory.merged_into),
          merged_ago: helpers.time_ago(memory.updated_at)
        }
      end,
      merges_pagination: helpers.pagination_props(merges_pagy),
      decisions: decisions.map do |decision|
        {
          id: decision.id,
          outcome: decision.outcome,
          outcome_label: decision.outcome.humanize,
          memory: helpers.memory_link_props(decision.memory),
          other_memory: helpers.memory_link_props(decision.other_memory),
          reason: decision.reason
        }
      end,
      decisions_pagination: helpers.pagination_props(decisions_pagy)
    }
  end
end
