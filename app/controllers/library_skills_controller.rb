class LibrarySkillsController < ApplicationController
  include AccountScoped

  def show
    library_skill = LibrarySkill.find_by!(name: params[:id])
    render inertia: "skills/library_show", props: {
      library_skill: helpers.library_skill_page_props(library_skill,
        added: Current.account.skills.exists?(library_name: library_skill.name)
      ),
      full: Current.account.skills.count >= Skill::ACCOUNT_LIMIT
    }
  end
end
