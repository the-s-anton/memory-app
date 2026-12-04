require "test_helper"

class SkillTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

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

  test "an imported skill keeps its source and licence through later saves" do
    @account.skills.save_from_assistant(creator: @membership, name: "pdf",
      description: "Work with PDFs", category: "writing", body: "1. Open it.",
      source_url: "https://github.com/anthropics/skills/blob/main/skills/pdf/SKILL.md",
      license: "Apache-2.0"
    )

    skill = @account.skills.save_from_assistant(creator: @membership, name: "pdf",
      description: "Work with PDFs our way", category: "writing", body: "1. Open it in Drive."
    )

    assert_equal [
      "https://github.com/anthropics/skills/blob/main/skills/pdf/SKILL.md",
      "Apache-2.0"
    ], skill.values_at(:source_url, :license)
  end

  test "a source must be a web link" do
    skill = @account.skills.new(name: "pdf", description: "PDFs", category: "writing",
      body: "1. Open it.", source_url: "javascript:alert(1)"
    )

    assert_not skill.valid?
    assert skill.errors.of_kind?(:source_url, :invalid)
  end

  test "an account holds more skills than the instructions list" do
    (Skill::CATALOG_LIMIT + 1).times do |index|
      unit_of_work do
        @account.skills.create!(name: "skill-#{index}", description: "d", category: "writing",
          body: "b"
        )
      end
    end

    assert_equal Skill::CATALOG_LIMIT + 1, @account.skills.count
  end

  test "only an abusive number of skills is refused" do
    @account.update_column(:skills_count, Skill::ACCOUNT_STORAGE_LIMIT)

    skill = @account.skills.build(name: "one-more", description: "d", category: "writing",
      body: "b"
    )
    assert_not skill.valid?
    assert_includes skill.errors[:base].join, Skill::ACCOUNT_STORAGE_LIMIT.to_fs(:delimited)
  end

  test "the catalog lists the newest skills and points to search for the rest" do
    (Skill::CATALOG_LIMIT + 2).times do |index|
      unit_of_work do
        @account.skills.create!(name: "skill-#{index}", description: "d", category: "writing",
          body: "b", updated_at: index.days.ago
        )
      end
    end

    lines = Skill.catalog_for([ @account ]).lines(chomp: true)

    assert_equal Skill::CATALOG_LIMIT + 1, lines.size
    assert_includes lines, "- skill-0 (Analytical Engine): d"
    assert_not_includes lines, "- skill-#{Skill::CATALOG_LIMIT + 1} (Analytical Engine): d"
    assert_equal "2 more skills aren't listed: search finds them by task.", lines.last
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
    history_version, diff = skill.reload.history.sole
    assert_equal "ada@example.com", history_version.editor.user.email_address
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

  test "a skill may be far longer than the Agent Skills format recommends" do
    body = "1. Check the release notes for this step.\n" * 2_500

    skill = @account.skills.save_from_assistant(creator: @membership, name: "release",
      description: "Ship a release", category: "operations", body:
    )

    assert_equal body.strip, skill.reload.body
  end

  test "only an abusive body size is refused" do
    skill = @account.skills.build(name: "blob", description: "d", category: "writing",
      body: "a" * (Skill::BODY_STORAGE_LIMIT + 1)
    )

    assert_not skill.valid?
    assert skill.errors.of_kind?(:body, :too_long)
  end

  test "a saved skill is embedded in passages for search" do
    stub_embeddings { synthetic_vector(3) }

    perform_enqueued_jobs only: Skills::EmbedJob do
      @account.skills.save_from_assistant(creator: @membership, name: "pr-review",
        description: "Review a pull request", category: "coding",
        body: "Read the diff.\n\n" + "Check every migration for a rollback. " * 120
      )
    end

    chunks = @account.skills.find_by!(name: "pr-review").chunks
    assert_operator chunks.size, :>, 1
    assert chunks.all? { |chunk| chunk.account_id == @account.id }
  end

  test "search finds skills by words in their name, description or body" do
    stub_embedding_outage
    deploy = @account.skills.create!(name: "deploy", description: "Ship to production",
      category: "operations", body: "1. Run the Kamal rollout.\n2. Watch the error tracker."
    )
    @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "1. Read the diff."
    )

    assert_equal [ deploy ], Skill.where(account: @account).search("kamal rollout").skills
    assert_equal [ deploy ], Skill.where(account: @account).search("production").skills
  end

  test "search finds a skill by meaning through its closest passage" do
    review = @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "1. Read the diff."
    )
    deploy = @account.skills.create!(name: "deploy", description: "Ship to production",
      category: "operations", body: "1. Run the rollout."
    )
    embed_skill_synthetically(review, synthetic_vector(1))
    embed_skill_synthetically(deploy, synthetic_vector(2))
    stub_embeddings("how do we check code changes" => synthetic_vector(1))

    assert_equal [ review ],
      Skill.where(account: @account).search("how do we check code changes").skills
  end

  private
  def embed_skill_synthetically(skill, vector)
    skill.chunks.create!(position: 0, content: skill.body, digest: "synthetic",
      embedding: vector, embedding_model: "text-embedding-3-small"
    )
  end
end
