require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"
require "rbconfig"

class DoctorTest < Minitest::Test
  SCRIPT = File.expand_path("../bin/doctor", __dir__)

  def test_wrong_ruby_fails_before_running_dependency_commands
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p("#{root}/bin")
      FileUtils.cp(SCRIPT, "#{root}/bin/doctor")
      File.write("#{root}/.ruby-version", "0.0.0\n")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/doctor")
      refute status.success?
      assert_includes output, "Ruby"
      assert_includes output, "mise install"
      refute_includes output, "Dependencies:"
    end
  end

  def test_failed_dependency_check_does_not_print_command_output_or_secrets
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p("#{root}/bin")
      FileUtils.cp(SCRIPT, "#{root}/bin/doctor")
      File.write("#{root}/.ruby-version", "#{RUBY_VERSION}\n")
      File.write("#{root}/bin/bundle", "#!/bin/sh\necho sentinel-secret >&2\nexit 1\n")
      FileUtils.chmod(0o755, "#{root}/bin/bundle")
      output, status = Open3.capture2e(
        { "PATH" => "#{root}/bin:#{ENV.fetch('PATH')}" },
        RbConfig.ruby, "#{root}/bin/doctor"
      )
      refute status.success?
      assert_includes output, "bundle install"
      refute_includes output, "sentinel-secret"
    end
  end
end
