class Accounts::SuggestionsController < ApplicationController
  include AccountScoped

  SKILL_LIMIT = 5

  def index
    render json: {
      pages: pages.map { |memory| helpers.memory_item_props(memory) },
      skills: helpers.skill_suggestion_props(skills)
    }
  end

  private
  # The account's skills whose name or description holds the words.
  def skills
    return [] if params[:q].blank?

    Current.account.skills.matching(params[:q]).alphabetically.limit(SKILL_LIMIT)
  end

  def pages
    memories = Current.account.memories
    if params[:q].present?
      memories.search(params[:q]).suggestions
    else
      memories.active.recently_updated.limit(Memory::Search::SUGGESTION_LIMIT)
    end
  end
end
