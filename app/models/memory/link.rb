class Memory::Link < ApplicationRecord
  RELATIONS = {
    works_at: "works_at",
    # A past employer: "former CTO of Acme" must never read as working there now.
    worked_at: "worked_at",
    part_of: "part_of",
    related_to: "related_to",
    supersedes: "supersedes",
    mentions: "mentions"
  }.freeze
  # parsed: from [[slug]] references; named: the page names another page's title in plain text.
  ORIGINS = { parsed: "parsed", named: "named", manual: "manual" }.freeze

  enum :relation, RELATIONS, validate: true
  enum :origin, ORIGINS, default: :parsed, validate: true

  belongs_to :account
  belongs_to :source, class_name: "Memory"
  belongs_to :target, class_name: "Memory", optional: true

  scope :resolved, -> { where.not(target_id: nil) }
  scope :unresolved, -> { where(target_id: nil) }
end
