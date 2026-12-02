class SkillsController < ApplicationController
  include AccountScoped

  before_action :set_skill, only: %i[ show destroy ]

  def index
    skills = Current.account.skills.alphabetically
    render inertia: "skills/index", props: {
      skills: skills.map { |skill| helpers.skill_item_props(skill) },
      limit: Skill::ACCOUNT_LIMIT,
      copy_prompt: render_to_string(partial: "assistants/skills_prompt", formats: :text,
        locals: { account: Current.account }
      ).strip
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

  def destroy
    @skill.destroy!
    redirect_to account_skills_path(Current.account), notice: "Removed #{@skill.name}."
  end

  private
  def set_skill
    @skill = Current.account.skills.find_by!(name: params[:id])
  end
end
