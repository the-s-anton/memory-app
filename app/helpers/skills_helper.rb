module SkillsHelper
  def skill_item_props(skill)
    {
      name: skill.name,
      description: skill.description,
      category: skill.category,
      category_label: skill.category.humanize,
      path: account_skill_path(skill.account_id, skill)
    }
  end

  # Skills in the search dialog, each opening its page.
  def skill_suggestion_props(skills)
    skills.map do |skill|
      {
        name: skill.name,
        description: Skill.catalog_description(skill.description),
        category_label: skill.category.humanize,
        path: account_skill_path(skill.account_id, skill)
      }
    end
  end

  def skill_page_props(skill)
    skill_item_props(skill).merge(
      content_html: skill_content_html(skill.body),
      creator: skill.creator&.user&.email_address,
      updated_at: skill.updated_at.iso8601,
      updated_ago: time_ago(skill.updated_at),
      source_url: skill.source_url,
      license: skill.license,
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
          origin_label: skill_version_origin(version),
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
  def skill_version_origin(version)
    "#{version.editor.user.email_address}'s assistant" if version.editor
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
