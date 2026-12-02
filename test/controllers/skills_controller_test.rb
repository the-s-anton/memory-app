require "test_helper"

class SkillsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:analytical_engine)
  end

  test "the skills page lists the account's skills" do
    @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "1. Read the diff."
    )

    get account_skills_path(@account)

    assert_response :success
    assert_inertia_component "skills/index"
    assert_equal [ "pr-review" ], inertia.props[:skills].pluck(:name)
    assert_includes inertia.props[:copy_prompt], skills_import_url
    assert_includes inertia.props[:copy_prompt], "\"Analytical Engine\""
  end

  test "a skill page shows its instructions and downloads as SKILL.md" do
    skill = @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "## Steps\n\n1. Read the diff."
    )

    get account_skill_path(@account, skill)
    assert_inertia_component "skills/show"
    assert_includes inertia.props[:skill][:content_html], "<h2>Steps</h2>"
    assert_equal [ nil, nil ], inertia.props[:skill].values_at(:source_url, :license)

    get account_skill_path(@account, skill, format: :md)
    assert_equal skill.skill_md, response.body
    assert_includes response.headers["Content-Disposition"], "SKILL.md"
  end

  test "a member removes a skill from the account" do
    skill = @account.skills.create!(name: "pr-review", description: "d", category: "coding",
      body: "b"
    )

    delete account_skill_path(@account, skill)

    assert_redirected_to account_skills_path(@account)
    assert_not Skill.exists?(skill.id)
  end

  test "another account's skills stay out of reach" do
    skill = accounts(:grace_personal).skills.create!(name: "notes", description: "d",
      category: "writing", body: "b"
    )

    get account_skill_path(accounts(:grace_personal), skill)

    assert_response :not_found
  end

  test "a skill's history shows each change, loaded when the dialog asks for it" do
    skill = @account.skills.save_from_assistant(creator: memberships(:ada_analytical_engine),
      name: "pr-review", description: "Review", category: "coding", body: "1. Read the diff."
    )
    @account.skills.save_from_assistant(creator: memberships(:ada_analytical_engine),
      name: "pr-review", description: "Review", category: "coding", body: "1. Open Jira."
    )

    get account_skill_path(@account, skill)
    assert_no_inertia_prop :history

    version_id = skill.versions.sole.id
    get account_skill_path(@account, skill, version: version_id)
    assert_equal version_id, inertia.props[:history][:open_version]
    version = inertia.props[:history][:versions].sole
    assert_equal "Edit", version[:kind_label]
    assert_includes version[:blocks].pluck(:change), "added"
  end
end
