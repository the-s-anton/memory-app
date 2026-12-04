# A procedure an account's assistants follow, such as reviewing a pull request the team's way.
# Skills belong to the account, so every member's assistants share them, and they live apart
# from memory pages: the writer and nightly upkeep never touch them. Assistants see one catalog
# line per skill and load the whole SKILL.md (https://agentskills.io) only when a task needs it.
class Skill < ApplicationRecord
  include Searchable

  CATEGORIES = {
    coding: "coding",
    sales: "sales",
    marketing: "marketing",
    product: "product",
    design: "design",
    data: "data",
    support: "support",
    operations: "operations",
    finance: "finance",
    legal: "legal",
    people: "people",
    research: "research",
    writing: "writing"
  }.freeze
  # Agent Skills limits: a name of at most 64 lowercase letters, digits and hyphens.
  NAME_LIMIT = 64
  # The Agent Skills limit; the catalog shows only a description's first sentence.
  DESCRIPTION_LIMIT = 1024
  CATALOG_DESCRIPTION_LENGTH = 160
  # Not a product limit: skills may be as long as their steps need (skills_get returns a long
  # one in parts). This only stops abuse, such as a pasted file filling the database.
  BODY_STORAGE_LIMIT = 1_000_000
  # Characters of SKILL.md that skills_get returns a call, about 10,000 tokens.
  PART_LENGTH = 40_000
  # Not a product limit: an account keeps as many skills as it uses. This only stops abuse,
  # such as a script saving skills in a loop.
  ACCOUNT_STORAGE_LIMIT = 1_000
  # Catalog lines in every connection's instructions, so they stay short however many skills
  # there are; search finds the rest.
  CATALOG_LIMIT = 50
  HISTORY_LIMIT = 30
  SOURCE_URL_LIMIT = 2048
  LICENSE_LIMIT = 100
  SNAPSHOT_ATTRIBUTES = %w[ description category body ].freeze

  enum :category, CATEGORIES, validate: true

  # The member whose save replaces the current text, recorded on the version it leaves behind.
  attr_accessor :editor

  normalizes :name, with: ->(name) { name.parameterize.first(NAME_LIMIT).delete_suffix("-") }
  normalizes :description, with: ->(description) { description.squish }
  normalizes :body, with: ->(body) { Memory.content_of(body).strip }
  normalizes :source_url, :license, with: ->(value) { value.strip.presence }

  belongs_to :account, counter_cache: true
  belongs_to :creator, class_name: "Membership", optional: true

  has_many :versions, -> { order(id: :desc) }, dependent: :delete_all

  validates :name, :description, :body, presence: true
  validates :name, uniqueness: { scope: :account_id }
  validates :description, length: { maximum: DESCRIPTION_LIMIT }
  validates :body, length: { maximum: BODY_STORAGE_LIMIT }
  validates :source_url, format: { with: WEB_LINK },
    length: { maximum: SOURCE_URL_LIMIT }, allow_nil: true
  validates :license, length: { maximum: LICENSE_LIMIT }, allow_nil: true
  validate :account_within_limit, on: :create

  scope :alphabetically, -> { order(:name) }
  # Name or description holding the words ("pr review" also finds pr-review).
  scope :matching, ->(query) do
    words = query.to_s.strip.first(Memory::QUERY_LENGTH_LIMIT)
    where("name ILIKE :text OR description ILIKE :text OR name ILIKE :slug",
      text: "%#{sanitize_sql_like(words)}%", slug: "%#{sanitize_sql_like(words.parameterize)}%"
    )
  end

  before_update :snapshot_previous_text, if: -> { (changed & SNAPSHOT_ATTRIBUTES).any? }

  # One line per skill, labelled with its account, for an assistant's instructions: the
  # CATALOG_LIMIT most recently saved, then a line pointing to search for the rest; nil when
  # none of the accounts has a skill.
  def self.catalog_for(accounts)
    names = accounts.to_h { |account| [ account.id, account.name ] }
    skills = where(account_id: names.keys)
    lines = skills.order(updated_at: :desc, id: :desc).limit(CATALOG_LIMIT)
      .pluck(:account_id, :name, :description).sort_by(&:second)
      .map do |account_id, name, description|
        "- #{name} (#{names[account_id]}): #{catalog_description(description)}"
      end
    unlisted = accounts.sum(&:skills_count) - lines.size
    if unlisted.positive?
      lines << "#{unlisted} more #{unlisted == 1 ? "skill isn't" : "skills aren't"} listed: " \
        "search finds them by task."
    end
    lines.join("\n").presence
  end

  # A description's first sentence, cut to a catalog line's length.
  def self.catalog_description(description)
    sentence = description[/\A.+?[.!?](?=\s|\z)/] || description
    sentence.truncate(CATALOG_DESCRIPTION_LENGTH, separator: " ")
  end

  # An assistant's save: a new skill, or a new text for the account's skill of that name. An
  # import names the link it came from and its licence; a later save without them keeps them.
  def self.save_from_assistant(
    creator:,
    name:,
    description:,
    category:,
    body:,
    source_url: nil,
    license: nil
  )
    skill = find_or_initialize_by(name: normalize_value_for(:name, name))
    skill.editor = creator
    skill.assign_attributes({ source_url:, license: }.compact)
    skill.update!(description:, category:, body:, creator: skill.creator || creator)
    skill
  end

  # The skill as a SKILL.md file, to load or install in any assistant that reads Agent Skills.
  def skill_md
    frontmatter = { "name" => name, "description" => description }.to_yaml.delete_prefix("---\n")
    "---\n#{frontmatter}---\n\n#{body}\n"
  end

  # PART_LENGTH characters of the SKILL.md from an offset, ending at a line break when one falls
  # in the part's second half, and the offset of the next part, nil for the last.
  def skill_md_part(offset = 0)
    text = skill_md
    part = text[offset, PART_LENGTH].to_s
    if offset + part.length < text.length
      line_end = part.rindex("\n")
      part = part[0..line_end] if line_end && line_end >= PART_LENGTH / 2
    end
    next_offset = offset + part.length
    [ part, (next_offset if next_offset < text.length) ]
  end

  def to_param
    name
  end

  # The newest versions, each with the line diff of the save that replaced it.
  def history(limit: HISTORY_LIMIT)
    replacement = body
    versions.includes(editor: :user).limit(limit).map do |version|
      diff = version.diff(replacement)
      replacement = version.body
      [ version, diff ]
    end
  end

  private
  def snapshot_previous_text
    previous = SNAPSHOT_ATTRIBUTES.index_with { |name| attribute_in_database(name) }
    versions.create!(editor:, **previous)
    versions.where.not(id: versions.limit(HISTORY_LIMIT).select(:id)).delete_all
  end

  def account_within_limit
    if account.skills_count >= ACCOUNT_STORAGE_LIMIT
      errors.add(:base, "An account holds at most " \
        "#{ACCOUNT_STORAGE_LIMIT.to_fs(:delimited)} skills; remove one first"
      )
    end
  end
end
