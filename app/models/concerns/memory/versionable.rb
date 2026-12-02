module Memory::Versionable
  extend ActiveSupport::Concern

  SNAPSHOT_ATTRIBUTES = %w[ title kind aliases body ].freeze
  HISTORY_LIMIT = 30

  included do
    # The Memory::Change being applied, recorded on the snapshot it causes.
    attr_accessor :applying_change

    has_many :versions, -> { order(id: :desc) }, dependent: :delete_all

    before_update :snapshot_previous_state, if: -> { body_changed? || status_changed? }
  end

  # The newest versions, each with the line diff of the change that replaced it. Each version's
  # replacement is the next newer one (or the page itself), so no version is loaded twice.
  def history(limit: HISTORY_LIMIT)
    replacement = body
    versions.includes(:change).limit(limit).map do |version|
      diff = version.diff(replacement)
      replacement = version.body
      [ version, diff ]
    end
  end

  private
  def snapshot_previous_state
    previous_state = SNAPSHOT_ATTRIBUTES.index_with { |name| attribute_in_database(name) }
    versions.create!(account: account, change: applying_change, **previous_state)
  end
end
