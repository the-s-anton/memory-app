# How changes are read back by people: by source and live on open pages.
module Memory::Change::Listable
  extend ActiveSupport::Concern

  included do
    scope :with_source, -> { where.not(source_url: nil) }

    after_commit -> { account.recount_memory_sources }, if: :new_applied_source?
    after_commit { account.refresh_open_pages }
  end

  private
  def new_applied_source?
    applied? && source_url? && (previously_new_record? || saved_change_to_status?)
  end
end
