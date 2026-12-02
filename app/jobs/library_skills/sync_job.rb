# Keeps the skills library in step with its upstream repositories (config/recurring.yml).
class LibrarySkills::SyncJob < ApplicationJob
  queue_as :default

  def perform
    LibrarySkill.sync
  end
end
