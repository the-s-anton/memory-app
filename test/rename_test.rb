require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"
require "rbconfig"

class RenameTest < Minitest::Test
  SCRIPT = File.expand_path("../bin/rename", __dir__)

  def with_copy
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p("#{dir}/bin")
      FileUtils.mkdir_p("#{dir}/config")
      FileUtils.cp(SCRIPT, "#{dir}/bin/rename")
      File.write("#{dir}/config/application.rb", "module RailsStarter\nend\n")
      File.write("#{dir}/config/database.yml", "database: rails_starter_test\n")
      File.write("#{dir}/notes.txt", "rails_starter should stay unchanged here")
      yield dir
    end
  end

  def test_renames_application_identity_without_rewriting_unrelated_files
    with_copy do |dir|
      output, status = Open3.capture2e(RbConfig.ruby, "#{dir}/bin/rename", "quiet_garden")
      assert status.success?, output
      assert_includes File.read("#{dir}/config/application.rb"), "module QuietGarden"
      assert_includes File.read("#{dir}/config/database.yml"), "quiet_garden_test"
      assert_equal "rails_starter should stay unchanged here", File.read("#{dir}/notes.txt")
    end
  end

  def test_rejects_invalid_names_before_writing
    with_copy do |dir|
      original = File.read("#{dir}/config/application.rb")
      [ "../oops", "my-app", "123app", "", "BadName" ].each do |name|
        _output, status = Open3.capture2e(RbConfig.ruby, "#{dir}/bin/rename", name)
        refute status.success?, name
        assert_equal original, File.read("#{dir}/config/application.rb")
      end
    end
  end
end
