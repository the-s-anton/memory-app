module SkillsHelper
  def skill_item_props(skill)
    {
      name: skill.name,
      description: skill.description,
      category: skill.category,
      category_label: skill.category.humanize,
      from_library: skill.library_name.present?,
      path: account_skill_path(skill.account_id, skill)
    }
  end

  def library_item_props(library_skill, added:)
    {
      name: library_skill.name,
      description: library_skill.description,
      category: library_skill.category,
      category_label: library_skill.category.humanize,
      added: added,
      path: account_library_skill_path(Current.account, library_skill)
    }
  end

  def library_skill_page_props(library_skill, added:)
    library_item_props(library_skill, added:).merge(
      content_html: skill_content_html(library_skill.body),
      license: library_skill.license,
      repository: library_skill.repository,
      upstream_url: library_skill.upstream_url,
      add_path: account_skills_path(Current.account),
      skill_path: (account_skill_path(Current.account, library_skill.name) if added)
    )
  end

  # "All" and each category the library holds, with how many skills it has.
  def skill_category_props(library)
    counts = library.map(&:category).tally
    [ { value: nil, label: "All", count: library.size } ] +
      Skill::CATEGORIES.values.select { |value| counts.key?(value) }.map do |value|
        { value: value, label: value.humanize, count: counts[value] }
      end
  end

  # Skills in the search dialog: an account's own open their page, a library one its preview.
  def skill_suggestion_props(skills)
    skills.map do |skill|
      library = skill.is_a?(LibrarySkill)
      {
        name: skill.name,
        description: Skill.catalog_description(skill.description),
        category_label: skill.category.humanize,
        library: library,
        path: library ? account_library_skill_path(Current.account, skill) :
          account_skill_path(Current.account, skill)
      }
    end
  end

  def skill_page_props(skill)
    skill_item_props(skill).merge(
      content_html: skill_content_html(skill.body),
      creator: skill.creator&.user&.email_address,
      updated_at: skill.updated_at.iso8601,
      updated_ago: time_ago(skill.updated_at),
      download_path: account_skill_path(skill.account_id, skill, format: :md),
      destroy_path: account_skill_path(skill.account_id, skill)
    )
  end

  # The shape the shared History dialog reads (MemoriesHelper#memory_history_props).
  def skill_history_props(skill, open_version: nil)
    replacement = skill
    {
      open_version: open_version,
      created_label: l(skill.created_at, format: :long),
      versions: skill.history.map do |version, diff|
        props = {
          id: version.id,
          kind_label: "Edit",
          origin_label: skill_version_origin(skill, version),
          reason: skill_change_reason(version, replacement),
          created_at: version.created_at.iso8601,
          created_ago: time_ago(version.created_at),
          blocks: history_blocks(diff)
        }
        replacement = version
        props
      end
    }
  end

  # Raw HTML in a skill is dropped by Commonmarker and the output is sanitized again.
  def skill_content_html(markdown)
    sanitize(Commonmarker.to_html(markdown))
  end

  private
  def skill_version_origin(skill, version)
    if version.editor
      "#{version.editor.user.email_address}'s assistant"
    elsif skill.library_name
      "a library update"
    end
  end

  def skill_change_reason(version, replacement)
    changes = []
    if version.description != replacement.description
      changes << "Description was “#{version.description}”."
    end
    if version.category != replacement.category
      changes << "Category was #{version.category.humanize}."
    end
    changes.join(" ").presence
  end
end
