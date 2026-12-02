require "test_helper"

class LibrarySkills::SyncJobTest < ActiveJob::TestCase
  test "the job syncs every configured source" do
    LibrarySkill::Source.all.each do |source|
      stub_skill_repository(source.repository, "a" * 40, {})
    end

    LibrarySkills::SyncJob.perform_now

    LibrarySkill::Source.all.each do |source|
      assert_requested :get, refs_url(source.repository)
    end
  end
end
