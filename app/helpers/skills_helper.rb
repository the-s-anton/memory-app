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

  def library_entry_props(entry, added:)
    {
      name: entry.name,
      description: entry.description,
      category: entry.category,
      category_label: entry.category.humanize,
      content_html: skill_content_html(entry.body),
      added: added,
      add_path: account_skills_path(Current.account),
      path: (account_skill_path(Current.account, entry.name) if added)
    }
  end

  def skill_category_props
    [ nil, *Skill::CATEGORIES.values ].map do |value|
      { value: value, label: value ? value.humanize : "All" }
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
          origin_label: version.editor ? "#{version.editor.user.email_address}'s assistant" : nil,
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
