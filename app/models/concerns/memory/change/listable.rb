# How changes are read back by people: a page at a time, by source and as daily counts.
module Memory::Change::Listable
  extend ActiveSupport::Concern

  PAGE_SIZE = 50
  ACTIVITY_DAYS = 30

  included do
    scope :with_source, -> { where.not(source_url: nil) }
    scope :page, ->(number) { newest_first.limit(PAGE_SIZE).offset(PAGE_SIZE * (number - 1)) }
  end

  class_methods do
    # Changes per day over the last ACTIVITY_DAYS days, oldest first, quiet days as zero.
    def daily_counts
      days = (Date.current - (ACTIVITY_DAYS - 1))..Date.current
      counts = where(created_at: days.first.beginning_of_day..).group("date(created_at)").count
      days.index_with { |day| counts.fetch(day, 0) }
    end
  end
end
