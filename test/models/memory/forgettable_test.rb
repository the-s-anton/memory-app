require "test_helper"

class Memory::ForgettableTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_personal)
    @account = @membership.account
    @memory = @account.memories.create!(creator: @membership, body: <<~MARKDOWN)
      ---
      title: Jane Doe
      kind: person
      ---
      Jane is CTO at Acme. She lives at 12 Elm Street. She likes chess.

      - Phone: 555-0100
      - Prefers email

      ## Timeline

      - 2026-03-02: Moved to 12 Elm Street
      - 2026-04-01: Joined Acme
    MARKDOWN
  end

  test "forgetting a fact removes its sentences and list lines and keeps the rest" do
    @memory.forget_text("elm street", by: @membership, origin: :mcp)

    assert_equal <<~MARKDOWN, @memory.reload.body
      ---
      title: Jane Doe
      kind: person
      ---
      Jane is CTO at Acme. She likes chess.

      - Phone: 555-0100
      - Prefers email

      ## Timeline

      - 2026-04-01: Joined Acme
    MARKDOWN
  end

  test "a forgotten fact leaves no trace in versions, changes or chunks" do
    @memory.update!(body: @memory.body.sub("She likes chess.", "She likes go."))
    @account.memory_changes.create!(origin: :mcp, submitted_by: @membership, status: :rejected,
      rejection_rule: "secret",
      markdown: "Jane moved to 12 Elm Street.", decision_reason: "duplicate: 12 Elm Street"
    )
    @memory.chunks.create!(account: @account, position: 0, content: "She lives at 12 Elm Street.",
      digest: "d", embedding: [ 0.1 ] * Memory::EMBEDDING_DIMENSIONS, embedding_model: "m"
    )

    @memory.forget_text("Elm Street", by: @membership, origin: :mcp)

    assert_not_includes @memory.versions.map(&:body).join, "Elm Street"
    assert_not_includes @account.memory_changes.pluck(:markdown, :decision_reason).flatten.join,
      "Elm Street"
    assert_empty @memory.chunks.where("content ILIKE ?", "%Elm Street%")
    assert_includes @memory.versions.last.body, "She likes chess."
  end

  test "a forgotten fact's source link goes with it, and other changes keep theirs" do
    moved = @account.memory_changes.create!(origin: :mcp, submitted_by: @membership,
      memory: @memory,
      status: :applied, kind: :append, markdown: "Jane moved to 12 Elm Street.",
      source_url: "https://example.com/jane-moved"
    )
    joined = @account.memory_changes.create!(origin: :mcp, submitted_by: @membership,
      memory: @memory, status: :applied, kind: :append, markdown: "Jane joined Acme.",
      source_url: "https://example.com/acme"
    )

    @memory.forget_text("Elm Street", by: @membership, origin: :mcp)

    assert_nil moved.reload.source_url
    assert_equal "https://example.com/acme", joined.reload.source_url
  end

  test "forgetting leaves a record that says what was done but not what was forgotten" do
    change = @memory.forget_text("Elm Street", by: @membership, origin: :mcp)

    assert_equal [ "forget", "applied", @memory, @membership ],
      [ change.kind, change.status, change.memory, change.submitted_by ]
    assert_not_includes change.markdown + change.decision_reason, "Elm"
  end

  test "a fact is also forgotten from the duplicates merged into the page" do
    duplicate = @account.memories.create!(creator: @membership,
      body: "---\ntitle: J. Doe\nkind: person\n---\nJ. Doe lives at 12 Elm Street.\n"
    )
    duplicate.update!(status: :archived, merged_into: @memory)

    @memory.forget_text("Elm Street", by: @membership, origin: :mcp)

    assert_not_includes duplicate.reload.body, "Elm Street"
  end

  test "forgetting a page deletes it, its history and its merged duplicates" do
    duplicate = @account.memories.create!(creator: @membership,
      body: "---\ntitle: J. Doe\nkind: person\n---\nJ. Doe likes chess.\n"
    )
    duplicate.update!(status: :archived, merged_into: @memory)
    @memory.update!(body: @memory.body.sub("chess", "go"))
    @account.memory_changes.create!(origin: :mcp, submitted_by: @membership, memory: @memory,
      kind: :edit, status: :applied, markdown: @memory.body,
      source_url: "https://example.com/jane"
    )
    @account.memory_changes.create!(origin: :mcp, submitted_by: @membership, status: :rejected,
      rejection_rule: "secret",
      target_slug: @memory.slug, markdown: "Jane Doe is 40.", decision_reason: "low_confidence: age"
    )

    change = @memory.forget(by: @membership, origin: :mcp)

    assert_not Memory.exists?(@memory.id)
    assert_not Memory.exists?(duplicate.id)
    assert_empty Memory::Version.where(memory_id: [ @memory.id, duplicate.id ])
    assert_not_includes @account.memory_changes.pluck(:markdown).join, "Jane"
    assert_equal [ "forget", "applied", nil ], [ change.kind, change.status, change.memory ]
    assert_not_includes change.decision_reason, "Jane"
    assert_equal @account.memory_changes.count, @account.reload.memory_changes_count
  end

  test "a fact counts as on the page whatever its case, but not when it spans lines" do
    assert @memory.contains_text?("12 ELM street")
    assert_not @memory.contains_text?("chess.\n\n- Phone")
  end
end
