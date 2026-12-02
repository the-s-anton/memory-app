# How changes are read back by people: by source and live on open pages.
module Memory::Change::Listable
  extend ActiveSupport::Concern

  included do
    scope :with_source, -> { where.not(source_url: nil) }

    after_commit { account.refresh_open_pages }
  end
end
