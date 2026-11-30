class Memory < ApplicationRecord
  include Embeddable, Linkable, Markdown, Versionable

  KINDS = {
    person: "person",
    company: "company",
    project: "project",
    topic: "topic",
    note: "note"
  }.freeze
  STATUSES = { active: "active", archived: "archived" }.freeze
  LIST_LIMIT = 300

  enum :kind, KINDS, validate: true
  enum :status, STATUSES, default: :active, validate: true

  belongs_to :account
  belongs_to :creator, class_name: "Membership"
  belongs_to :merged_into, class_name: "Memory", optional: true

  validates :title, :body, presence: true

  scope :recently_updated, -> { order(updated_at: :desc, id: :desc) }

  def to_param
    slug
  end
end
