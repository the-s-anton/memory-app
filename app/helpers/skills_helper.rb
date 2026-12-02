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
      updated_ago: "#{time_ago_in_words(skill.updated_at)} ago",
      download_path: account_skill_path(skill.account_id, skill, format: :md),
      destroy_path: account_skill_path(skill.account_id, skill)
    )
  end

  # Raw HTML in a skill is dropped by Commonmarker and the output is sanitized again.
  def skill_content_html(markdown)
    sanitize(Commonmarker.to_html(markdown))
  end
end
