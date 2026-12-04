require "test_helper"

class Accounts::DownloadsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "all of an account's memories download as Markdown files in a zip, archived ones apart" do
    old = @account.memories.create!(creator: memberships(:ada_personal), status: :archived,
      body: "---\ntitle: Old plan\nkind: note\n---\nSuperseded.\n"
    )

    get account_download_path(@account)

    assert_response :success
    assert_equal "application/zip", response.media_type
    assert_match(/attachment; filename="personal-memories-\d{4}-\d{2}-\d{2}\.zip"/,
      response.headers["Content-Disposition"]
    )
    pages = zip_entries(response.body).reject do |name, _|
      name.match?(%r{\A(history|skills)/|\.csv\z})
    end
    assert_equal({ "acme.md" => memories(:acme).body, "archived/old-plan.md" => old.body }, pages)
  end

  test "the download also holds earlier versions, skills with theirs, and the change log" do
    acme = memories(:acme)
    acme.versions.create!(account: @account, title: "Acme", kind: acme.kind,
      body: "---\ntitle: Acme\n---\nAcme was a startup.\n", created_at: Time.utc(2026, 11, 1, 9)
    )
    skill = @account.skills.create!(name: "pr-review", description: "Review a pull request",
      category: "coding", body: "Read the diff first."
    )
    skill.versions.create!(description: "Review a PR", category: "coding",
      body: "Read the diff.", created_at: Time.utc(2026, 11, 2, 10)
    )
    @account.memory_changes.create!(origin: :mcp, memory: acme, kind: :edit, status: :rejected,
      rejection_rule: "secret", markdown: "token sk-live-secret", decision_reason: "Holds a secret",
      created_at: Time.utc(2026, 11, 3, 11)
    )

    get account_download_path(@account)

    entries = zip_entries(response.body)
    assert_equal "---\ntitle: Acme\n---\nAcme was a startup.\n",
      entries.fetch("history/acme/2026-11-01T09-00-00Z.md")
    assert_equal skill.skill_md, entries.fetch("skills/pr-review/SKILL.md")
    assert_equal "Read the diff.", entries.fetch("skills/pr-review/history/2026-11-02T10-00-00Z.md")
    changes = CSV.parse(entries.fetch("changes.csv"), headers: true)
    assert_equal [ "2026-11-03T11:00:00Z", "mcp", "rejected", "edit", "acme", "Holds a secret" ],
      changes.first.fields.values_at(0, 1, 2, 3, 4, 6)
    assert_not_includes entries.fetch("changes.csv"), "sk-live-secret"
  end

  test "a person downloads a few exports in a while, since each is built in memory" do
    Accounts::DownloadsController::LIMIT.times { get account_download_path(@account) }
    assert_response :success

    get account_download_path(@account)

    assert_response :too_many_requests
  end

  test "another account's memories can't be downloaded" do
    get account_download_path(accounts(:grace_personal))

    assert_response :not_found
  end

  private
  def zip_entries(data)
    Zip::File.open_buffer(StringIO.new(data)).entries.to_h do |entry|
      [ entry.name, entry.get_input_stream.read.force_encoding(Encoding::UTF_8) ]
    end
  end
end
