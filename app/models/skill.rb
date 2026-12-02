# A procedure an account's assistants follow, such as reviewing a pull request the team's way.
# Skills belong to the account, so every member's assistants share them, and they live apart
# from memory pages: the writer and nightly upkeep never touch them. Assistants see one catalog
# line per skill and load the whole SKILL.md (https://agentskills.io) only when a task needs it.
class Skill < ApplicationRecord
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
  # About 5,000 tokens, the size the Agent Skills format recommends for a SKILL.md body.
  BODY_LIMIT = 20_000
  # Keeps the catalog that every connection's instructions carry short.
  ACCOUNT_LIMIT = 50
  HISTORY_LIMIT = 30
  SNAPSHOT_ATTRIBUTES = %w[ description category body ].freeze

  enum :category, CATEGORIES, validate: true

  # The member whose save replaces the current text, recorded on the version it leaves behind.
  attr_accessor :editor

  normalizes :name, with: ->(name) { name.parameterize.first(NAME_LIMIT).delete_suffix("-") }
  normalizes :description, with: ->(description) { description.squish }
  normalizes :body, with: ->(body) { Memory.content_of(body).strip }

  belongs_to :account
  belongs_to :creator, class_name: "Membership", optional: true

  has_many :versions, -> { order(id: :desc) }, dependent: :delete_all

  validates :name, :description, :body, presence: true
  validates :name, uniqueness: { scope: :account_id }
  validates :description, length: { maximum: DESCRIPTION_LIMIT }
  validates :body, length: { maximum: BODY_LIMIT }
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

  # One line per skill, labelled with its account, for an assistant's instructions; nil when
  # none of the accounts has a skill.
  def self.catalog_for(accounts)
    names = accounts.to_h { |account| [ account.id, account.name ] }
    lines = where(account_id: names.keys).alphabetically.pluck(:account_id, :name, :description)
      .map do |account_id, name, description|
        "- #{name} (#{names[account_id]}): #{catalog_description(description)}"
      end
    lines.join("\n").presence
  end

  # A description's first sentence, cut to a catalog line's length.
  def self.catalog_description(description)
    sentence = description[/\A.+?[.!?](?=\s|\z)/] || description
    sentence.truncate(CATALOG_DESCRIPTION_LENGTH, separator: " ")
  end

  # An assistant's save: a new skill, or a new text for the account's skill of that name. A
  # library copy it changes stops following library updates.
  def self.save_from_assistant(creator:, name:, description:, category:, body:)
    skill = find_or_initialize_by(name: normalize_value_for(:name, name))
    skill.editor = creator
    skill.update!(description:, category:, body:, creator: skill.creator || creator,
      library_digest: nil
    )
    skill
  end

  # Copies a library skill into the account; an account that already has it keeps its own copy.
  def self.add_from_library(library_skill, creator:)
    find_by(name: library_skill.name) || create!(name: library_skill.name,
      description: library_skill.description, category: library_skill.category,
      body: library_skill.body, library_name: library_skill.name,
      library_digest: library_skill.digest, creator:
    )
  end

  # The skill as a SKILL.md file, to load or install in any assistant that reads Agent Skills.
  def skill_md
    frontmatter = { "name" => name, "description" => description }.to_yaml.delete_prefix("---\n")
    "---\n#{frontmatter}---\n\n#{body}\n"
  end

  # A newer library text for a copy nobody changed; the replaced text becomes a version.
  def update_from_library(library_skill)
    self.editor = nil
    update!(description: library_skill.description, category: library_skill.category,
      body: library_skill.body, library_digest: library_skill.digest
    )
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
  end

  def account_within_limit
    if account.skills.count >= ACCOUNT_LIMIT
      errors.add(:base, "An account holds at most #{ACCOUNT_LIMIT} skills; remove one first")
    end
  end
end
