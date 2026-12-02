class SkillsController < ApplicationController
  include AccountScoped

  before_action :set_skill, only: %i[ show destroy ]

  def index
    skills = Current.account.skills.alphabetically.to_a
    added = skills.filter_map(&:library_name).to_set
    render inertia: "skills/index", props: {
      skills: skills.map { |skill| helpers.skill_item_props(skill) },
      library: Skill::Library.all.map do |entry|
        helpers.library_entry_props(entry, added: added.include?(entry.name))
      end,
      categories: helpers.skill_category_props,
      limit: Skill::ACCOUNT_LIMIT
    }
  end

  def show
    respond_to do |format|
      format.html do
        history = -> { helpers.skill_history_props(@skill, open_version: params[:version]) }
        render inertia: "skills/show", props: {
          skill: helpers.skill_page_props(@skill),
          history: params[:version] ? history : InertiaRails.optional(&history)
        }
      end
      format.md do
        send_data @skill.skill_md, type: Mime[:md], filename: "SKILL.md"
      end
    end
  end

  def create
    entry = Skill::Library.find(params.expect(:library_name))
    skill = Current.account.skills.add_from_library(entry, creator: Current.membership)
    redirect_to account_skill_path(Current.account, skill), notice: "Added #{skill.name}."
  rescue ActiveRecord::RecordInvalid => error
    redirect_to account_skills_path(Current.account),
      alert: error.record.errors.full_messages.to_sentence
  end

  def destroy
    @skill.destroy!
    redirect_to account_skills_path(Current.account), notice: "Removed #{@skill.name}."
  end

  private
  def set_skill
    @skill = Current.account.skills.find_by!(name: params[:id])
  end
end
