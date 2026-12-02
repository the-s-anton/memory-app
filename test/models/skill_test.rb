require "test_helper"

class SkillTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:analytical_engine)
    @membership = memberships(:ada_analytical_engine)
  end

  test "an assistant's save adds a skill, then replaces it under the same name" do
    skill = @account.skills.save_from_assistant(creator: @membership, name: "PR Review",
      description: "Review a pull request", category: "coding", body: "1. Read the diff."
    )

    assert_equal "pr-review", skill.name
    assert skill.persisted?

    assert_no_difference -> { @account.skills.count } do
      @account.skills.save_from_assistant(creator: @membership, name: "pr-review",
        description: "Review a pull request, checking Jira first", category: "coding",
        body: "1. Open the Jira ticket.\n2. Read the diff."
      )
    end
    assert_equal "Review a pull request, checking Jira first", skill.reload.description
  end

  test "a body sent as a whole SKILL.md keeps only the instructions" do
    skill = @account.skills.save_from_assistant(creator: @membership, name: "notes",
      description: "Take notes", category: "writing",
      body: "---\nname: notes\ndescription: Take notes\n---\n# Notes\n\nWrite them down.\n"
    )

    assert_equal "# Notes\n\nWrite them down.", skill.body
  end

  test "a skill reads back as a SKILL.md file other assistants can install" do
    skill = @account.skills.save_from_assistant(creator: @membership, name: "notes",
      description: "Take notes: during meetings", category: "writing", body: "Write them down."
    )

    assert_equal "---\nname: notes\ndescription: 'Take notes: during meetings'\n---\n\n" \
      "Write them down.\n", skill.skill_md
  end

  test "a library skill is copied into the account once" do
    library_skill = create_library_skill("pr-review")

    skill = @account.skills.add_from_library(library_skill, creator: @membership)
    assert_equal [ "pr-review", "coding", "pr-review", library_skill.digest ],
      [ skill.name, skill.category, skill.library_name, skill.library_digest ]
    assert_equal library_skill.body, skill.body

    assert_no_difference -> { @account.skills.count } do
      assert_equal skill, @account.skills.add_from_library(library_skill, creator: @membership)
    end
  end

  test "an assistant's change to a library copy stops it following the library" do
    skill = @account.skills.add_from_library(create_library_skill("pr-review"),
      creator: @membership
    )

    @account.skills.save_from_assistant(creator: @membership, name: "pr-review",
      description: "Our review", category: "coding", body: "1. Check Jira."
    )

    assert_nil skill.reload.library_digest
  end

  test "an account holds a bounded number of skills" do
    Skill::ACCOUNT_LIMIT.times do |index|
      @account.skills.create!(name: "skill-#{index}", description: "d", category: "writing",
        body: "b"
      )
    end

    skill = @account.skills.build(name: "one-more", description: "d", category: "writing",
      body: "b"
    )
    assert_not skill.valid?
    assert_includes skill.errors[:base].join, Skill::ACCOUNT_LIMIT.to_s
  end

  test "the catalog shows a long description's first sentence" do
    @account.skills.create!(name: "call-prep", category: "sales", body: "b",
      description: "Pre-call brief for a meeting. Use when the user asks \"prep me\"."
    )

    assert_equal "- call-prep (Analytical Engine): Pre-call brief for a meeting.",
      Skill.catalog_for([ @account ])
  end

  test "the catalog lists every account's skills in one line each, under the account" do
    @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "b"
    )

    catalog = Skill.catalog_for([ accounts(:ada_personal), @account ])

    assert_equal "- pr-review (Analytical Engine): Review a pull request", catalog
    assert_nil Skill.catalog_for([ accounts(:ada_personal) ])
  end

  test "each save keeps the text it replaced and who changed it" do
    skill = @account.skills.save_from_assistant(creator: @membership, name: "pr-review",
      description: "Review a pull request", category: "coding", body: "1. Read the diff."
    )
    assert_empty skill.versions

    @account.skills.save_from_assistant(creator: memberships(:ada_personal), name: "pr-review",
      description: "Review a pull request", category: "coding",
      body: "1. Open the Jira ticket.\n2. Read the diff."
    )

    version = skill.versions.sole
    assert_equal "1. Read the diff.", version.body
    assert_equal memberships(:ada_personal), version.editor
    _, diff = skill.reload.history.sole
    assert_equal [
      [ :removed, "1. Read the diff." ],
      [ :added, "1. Open the Jira ticket." ],
      [ :added, "2. Read the diff." ]
    ], diff
  end

  test "a save with the same text keeps no version" do
    attributes = {
      creator: @membership,
      name: "notes",
      description: "Take notes",
      category: "writing",
      body: "Write them down."
    }
    skill = @account.skills.save_from_assistant(**attributes)

    @account.skills.save_from_assistant(**attributes)

    assert_empty skill.versions
  end
end
