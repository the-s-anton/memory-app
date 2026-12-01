# How changes are read back by people: by source, as daily counts and live on open pages.
module Memory::Change::Listable
  extend ActiveSupport::Concern

  ACTIVITY_DAYS = 30

  included do
    scope :with_source, -> { where.not(source_url: nil) }

    after_commit -> { account.recount_memory_sources }, if: :new_applied_source?
    after_commit { account.refresh_open_pages }
  end

  class_methods do
    # Changes per day over the last ACTIVITY_DAYS days, oldest first, quiet days as zero.
    def daily_counts
      days = (Date.current - (ACTIVITY_DAYS - 1))..Date.current
      counts = where(created_at: days.first.beginning_of_day..).group("date(created_at)").count
      days.index_with { |day| counts.fetch(day, 0) }
    end
  end

  private
  def new_applied_source?
    applied? && source_url? && (previously_new_record? || saved_change_to_status?)
  end
end
