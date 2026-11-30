module Memory::Versionable
  extend ActiveSupport::Concern

  SNAPSHOT_ATTRIBUTES = %w[ title kind aliases body ].freeze

  included do
    has_many :versions, -> { order(id: :desc) }, dependent: :delete_all

    before_update :snapshot_previous_state, if: :body_changed?
  end

  def restore(version)
    update!(body: version.body)
  end

  private
  def snapshot_previous_state
    versions.create!(account: account, **SNAPSHOT_ATTRIBUTES.index_with do |name|
      attribute_in_database(name)
    end
    )
  end
end
