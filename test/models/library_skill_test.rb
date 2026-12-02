require "test_helper"

class LibrarySkillTest < ActiveSupport::TestCase
  setup do
    @source = LibrarySkill::Source.new(key: "plugins", repository: "acme/plugins",
      skills: "*/skills/*", categories: { "sales" => "sales", "engineering" => "coding" }
    )
    @files = {
      "LICENSE" => SkillLibraryTestHelper::APACHE_LICENSE,
      "sales/skills/call-prep/SKILL.md" => skill_markdown("call-prep",
        "Prepare for a call. Use before a meeting.", "1. Read the account."
      ),
      "engineering/skills/code-review/SKILL.md" => skill_markdown("code-review",
        "Review code.", "1. Read the diff."
      ),
      "engineering/skills/debug/SKILL.md" => skill_markdown("debug", "Debug.", "1. Reproduce."),
      "engineering/skills/debug/scripts/trace.py" => "print(1)\n",
      "bio/skills/qc/SKILL.md" => skill_markdown("qc", "Check quality.", "1. Look.")
    }
  end

  test "a sync keeps self-contained skills in mapped folders, with licence and commit" do
    stub_skill_repository("acme/plugins", "a" * 40, @files)

    LibrarySkill.sync([ @source ])

    assert_equal %w[ call-prep code-review ], LibrarySkill.alphabetically.pluck(:name)
    skill = LibrarySkill.find_by!(name: "call-prep")
    assert_equal [ "sales", "Apache-2.0", "a" * 40, "1. Read the account." ],
      skill.values_at(:category, :license, :upstream_commit, :body)
    assert_equal "https://github.com/acme/plugins/blob/#{"a" * 40}/sales/skills/call-prep/SKILL.md",
      skill.upstream_url
  end

  test "skills without a licence that allows redistribution are left out" do
    stub_skill_repository("acme/plugins", "a" * 40, @files.except("LICENSE"))

    LibrarySkill.sync([ @source ])

    assert_empty LibrarySkill.all
  end

  test "syncing the same commit again downloads nothing" do
    stub_skill_repository("acme/plugins", "a" * 40, @files)
    LibrarySkill.sync([ @source ])

    LibrarySkill.sync([ @source ])

    assert_requested :get, "#{LibrarySkill::Source::ARCHIVE_URL}/acme/plugins/tar.gz/#{"a" * 40}",
      times: 1
  end

  test "an upstream update reaches unchanged account copies as a version, never changed ones" do
    stub_skill_repository("acme/plugins", "a" * 40, @files)
    LibrarySkill.sync([ @source ])
    library_skill = LibrarySkill.find_by!(name: "call-prep")
    unchanged = accounts(:ada_personal).skills.add_from_library(library_skill,
      creator: memberships(:ada_personal)
    )
    changed = accounts(:analytical_engine).skills.add_from_library(library_skill,
      creator: memberships(:ada_analytical_engine)
    )
    accounts(:analytical_engine).skills.save_from_assistant(
      creator: memberships(:ada_analytical_engine), name: "call-prep",
      description: "Prepare for a call our way.", category: "sales", body: "1. Check Jira."
    )

    @files["sales/skills/call-prep/SKILL.md"] = skill_markdown("call-prep",
      "Prepare for a call. Use before a meeting.", "1. Read the account.\n2. Read the notes."
    )
    stub_skill_repository("acme/plugins", "d" * 40, @files)
    LibrarySkill.sync([ @source ])

    assert_equal "1. Read the account.\n2. Read the notes.", unchanged.reload.body
    assert_equal "1. Read the account.", unchanged.versions.sole.body
    assert_nil unchanged.versions.sole.editor
    assert_equal "1. Check Jira.", changed.reload.body
  end

  test "a skill removed upstream leaves the library, and account copies stay" do
    stub_skill_repository("acme/plugins", "a" * 40, @files)
    LibrarySkill.sync([ @source ])
    library_skill = LibrarySkill.find_by!(name: "code-review")
    copy = accounts(:ada_personal).skills.add_from_library(library_skill,
      creator: memberships(:ada_personal)
    )

    stub_skill_repository("acme/plugins", "d" * 40,
      @files.except("engineering/skills/code-review/SKILL.md")
    )
    LibrarySkill.sync([ @source ])

    assert_not LibrarySkill.exists?(name: "code-review")
    assert copy.reload.persisted?
  end

  test "a source that fails is reported and the others still sync" do
    stub_request(:get, refs_url("acme/broken"))
      .to_return(status: 500)
    broken = LibrarySkill::Source.new(key: "broken", repository: "acme/broken",
      skills: "skills/*", categories: { "default" => "coding" }
    )
    stub_skill_repository("acme/plugins", "a" * 40, @files)

    LibrarySkill.sync([ broken, @source ])

    assert_equal 2, LibrarySkill.count
  end

  test "the configured sources map only to known categories" do
    LibrarySkill::Source.all.each do |source|
      assert_empty source.categories.values - Skill::CATEGORIES.values, source.key
    end
  end
end
