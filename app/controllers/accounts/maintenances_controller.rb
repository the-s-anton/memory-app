class Accounts::MaintenancesController < ApplicationController
  include AccountScoped

  LIMIT = 50

  def show
    @merged = Current.account.memories.merged.includes(:merged_into).recently_updated.limit(LIMIT)
    @pair_decisions = Current.account.memory_pair_decisions.includes(:memory, :other_memory)
      .order(updated_at: :desc, id: :desc).limit(LIMIT)
  end
end
