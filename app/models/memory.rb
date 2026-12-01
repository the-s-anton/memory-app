class Memory < ApplicationRecord
  include Embeddable, Identifiable, Linkable, Markdown, Mergeable, Searchable, Versionable

  KINDS = {
    person: "person",
    company: "company",
    project: "project",
    topic: "topic",
    note: "note"
  }.freeze
  STATUSES = { active: "active", archived: "archived" }.freeze

  enum :kind, KINDS, validate: true
  enum :status, STATUSES, default: :active, validate: true

  belongs_to :account
  belongs_to :creator, class_name: "Membership"
  belongs_to :merged_into, class_name: "Memory", optional: true

  has_many :memory_changes, class_name: "Memory::Change", dependent: :delete_all

  validates :title, :body, presence: true

  scope :recently_updated, -> { order(updated_at: :desc, id: :desc) }

  after_create -> { account.onboard }

  def to_param
    slug
  end

  def filename
    "#{slug}.md"
  end
end
