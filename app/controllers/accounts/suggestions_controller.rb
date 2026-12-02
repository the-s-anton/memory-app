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
  # Skills whose name or description holds the words: the account's own first, then the
  # library's ones the account hasn't added.
  def skills
    return [] if params[:q].blank?

    own = Current.account.skills.matching(params[:q]).alphabetically.limit(SKILL_LIMIT).to_a
    library = LibrarySkill.matching(params[:q]).where.not(name: own.map(&:name))
      .alphabetically.limit(SKILL_LIMIT).to_a
    (own + library).first(SKILL_LIMIT)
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
