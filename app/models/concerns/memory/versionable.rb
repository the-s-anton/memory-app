module Memory::Versionable
  extend ActiveSupport::Concern

  SNAPSHOT_ATTRIBUTES = %w[ title kind aliases body ].freeze

  included do
    # The Memory::Change being applied, recorded on the snapshot it causes.
    attr_accessor :applying_change

    has_many :versions, -> { order(id: :desc) }, dependent: :delete_all

    before_update :snapshot_previous_state, if: -> { body_changed? || status_changed? }
  end

  # Restoring is a web change like any edit, so it is validated and versioned too.
  def restore(version, submitted_by:)
    account.memory_changes.submit(origin: :web, kind: :edit, target_slug: slug,
      markdown: version.body, submitted_by: submitted_by,
      decision_reason: "Restored the version from #{version.created_at.to_fs(:long)}"
    )
  end

  private
  def snapshot_previous_state
    previous_state = SNAPSHOT_ATTRIBUTES.index_with { |name| attribute_in_database(name) }
    versions.create!(account: account, change: applying_change, **previous_state)
  end
end
