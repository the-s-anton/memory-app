class Accounts::MaintenancesController < ApplicationController
  include AccountScoped

  PAGE_SIZE = 25

  def show
    @merges_pagy, @merged = pagy(
      Current.account.memories.merged.includes(:merged_into).recently_updated,
      limit: PAGE_SIZE, page_key: "merges_page", count: Current.account.merged_memories_count
    )
    @decisions_pagy, @pair_decisions = pagy(
      Current.account.memory_pair_decisions.includes(:memory, :other_memory)
        .order(updated_at: :desc, id: :desc),
      limit: PAGE_SIZE, page_key: "decisions_page"
    )
  end
end
