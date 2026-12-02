class Accounts::SuggestionsController < ApplicationController
  include AccountScoped

  def index
    render json: { pages: pages.map { |memory| helpers.memory_item_props(memory) } }
  end

  private
  def pages
    memories = Current.account.memories
    if params[:q].present?
      memories.search(params[:q]).suggestions
    else
      memories.active.recently_updated.limit(Memory::Search::SUGGESTION_LIMIT)
    end
  end
end
