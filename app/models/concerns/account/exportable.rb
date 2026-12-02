require "csv"

# Everything an account holds, to take away as plain files in one zip:
#
#   <slug>.md, archived/<slug>.md          every page as it stands
#   history/<slug>/<time>.md               each earlier version of a page
#   skills/<name>/SKILL.md                 every skill, installable in any Agent Skills reader
#   skills/<name>/history/<time>.md        each earlier text of a skill
#   changes.csv                            every submitted change: when, from where, outcome, why
#
# Submitted Markdown stays out of changes.csv: rejected submissions can hold the secrets the
# write checks turned away. Built in memory: pages, skills and their versions are capped in size.
module Account::Exportable
  extend ActiveSupport::Concern

  CHANGE_COLUMNS = %w[
    created_at
    origin
    status
    kind
    page
    source_url
    decision_reason
    rejection_rule
  ].freeze

  def export_zip
    Zip::OutputStream.write_buffer do |zip|
      names = Set.new
      # Two versions saved within the same second get -2, -3 after the time.
      add = ->(name, content) do
        base, number = name, 1
        name = base.sub(/\.md\z/, "-#{number += 1}.md") while names.include?(name)
        names << name
        zip.put_next_entry(name)
        zip.write(content)
      end

      memories.select(:id, :slug, :status, :body).find_each do |memory|
        add.(memory.archived? ? "archived/#{memory.filename}" : memory.filename, memory.body)
      end
      Memory::Version.where(account_id: id).joins(:memory)
        .select("memory_versions.id, memory_versions.body, memory_versions.created_at")
        .select("memories.slug")
        .find_each do |version|
          add.("history/#{version.slug}/#{stamp(version.created_at)}.md", version.body)
        end
      skills.find_each { |skill| add.("skills/#{skill.name}/SKILL.md", skill.skill_md) }
      Skill::Version.joins(:skill).where(skills: { account_id: id })
        .select("skill_versions.id, skill_versions.body, skill_versions.created_at, skills.name")
        .find_each do |version|
          add.("skills/#{version.name}/history/#{stamp(version.created_at)}.md", version.body)
        end
      add.("changes.csv", changes_csv)
    end.string
  end

  private
  def stamp(time)
    time.utc.iso8601.tr(":", "-")
  end

  def changes_csv
    CSV.generate do |csv|
      csv << CHANGE_COLUMNS
      memory_changes.left_joins(:memory).order(:created_at)
        .pluck("memory_changes.created_at", :origin, "memory_changes.status", :kind,
          "memories.slug", :source_url, :decision_reason, :rejection_rule
        )
        .each { |created_at, *rest| csv << [ created_at.utc.iso8601, *rest ] }
    end
  end
end
