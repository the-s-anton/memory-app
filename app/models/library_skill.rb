# A skill anyone can add to an account, synced from a maintained open-source repository
# (config/skill_sources.yml, LibrarySkill::Source) with its licence and upstream commit. Adding
# one copies it into the account; a copy nobody changed follows later upstream updates as new
# versions, and a copy an assistant changed is never touched again.
class LibrarySkill < ApplicationRecord
  validates :name, :description, :body, :source, :license, :upstream_url, :upstream_commit,
    presence: true
  validates :name, uniqueness: true
  validates :category, inclusion: { in: Skill::CATEGORIES.values }
  validates :description, length: { maximum: Skill::DESCRIPTION_LIMIT }
  validates :body, length: { maximum: Skill::BODY_LIMIT }

  scope :alphabetically, -> { order(:name) }
  # Name or description holding the words ("pr review" also finds pr-review).
  scope :matching, ->(query) do
    words = query.to_s.strip.first(Memory::QUERY_LENGTH_LIMIT)
    where("name ILIKE :text OR description ILIKE :text OR name ILIKE :slug",
      text: "%#{sanitize_sql_like(words)}%", slug: "%#{sanitize_sql_like(words.parameterize)}%"
    )
  end

  # Pulls every source; a failing source is reported and the others still sync.
  def self.sync(sources = LibrarySkill::Source.all)
    sources.each { |source| Rails.error.handle { source.sync } }
  end

  # Identifies the text an account copy was made from, so updates reach only unchanged copies.
  def digest
    Digest::SHA256.hexdigest([ description, category, body ].join("\0"))
  end

  # Brings account copies made from `previous_digest`, and unchanged since, to this text.
  def update_copies(previous_digest)
    Skill.where(library_name: name, library_digest: previous_digest).find_each do |skill|
      skill.update_from_library(self)
    end
  end

  # The upstream repository, as owner/name.
  def repository
    URI(upstream_url).path.split("/")[1, 2].join("/")
  end

  def to_param
    name
  end
end
