require "minitest/autorun"
require "tmpdir"
require "fileutils"
require "open3"
require "rbconfig"

class DocumentationTest < Minitest::Test
  SCRIPT = File.expand_path("../bin/check-docs", __dir__)

  def with_copy
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p("#{root}/bin")
      FileUtils.cp(SCRIPT, "#{root}/bin/check-docs")
      %w[AGENTS CLAUDE README].each { |name| File.write("#{root}/#{name}.md", "# Entry point\n") }
      yield root
    end
  end

  def test_moved_document_fails_until_its_discovery_link_is_repaired
    with_copy do |root|
      File.write("#{root}/AGENTS.md", "Read [setup](setup.md).\n")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      refute status.success?
      assert_includes output, "setup.md"

      File.write("#{root}/setup.md", "# Setup\n")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      assert status.success?, output
    end
  end

  def test_skill_mirror_must_resolve_to_the_canonical_skill
    with_copy do |root|
      skill = "#{root}/.agents/skills/review-change"
      FileUtils.mkdir_p(skill)
      File.write("#{skill}/SKILL.md", <<~YAML)
        ---
        name: review-change
        description: Review a candidate diff.
        ---
        # Review
      YAML
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      refute status.success?
      assert_includes output, "canonical skill directory"

      FileUtils.mkdir_p("#{root}/.claude/skills")
      File.symlink("../../.agents/skills/review-change", "#{root}/.claude/skills/review-change")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      assert status.success?, output
    end
  end

  def test_missing_agent_entry_point_cannot_silently_pass
    with_copy do |root|
      File.delete("#{root}/AGENTS.md")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      refute status.success?
      assert_includes output, "AGENTS.md"
    end
  end

  def test_removed_skill_cannot_leave_a_broken_client_mirror
    with_copy do |root|
      FileUtils.mkdir_p("#{root}/.claude/skills")
      File.symlink("../../.agents/skills/removed-skill", "#{root}/.claude/skills/removed-skill")
      output, status = Open3.capture2e(RbConfig.ruby, "#{root}/bin/check-docs")
      refute status.success?
      assert_includes output, "removed-skill"
    end
  end
end
