require "test_helper"

class MemoryTest < ActiveSupport::TestCase
  JANE = <<~MARKDOWN
    ---
    title: Jane Doe
    kind: Person
    aliases: [Jane D., jane@acme.com]
    ---
    Jane is CTO at Acme and the decision-maker on infrastructure spend. Prefers short written updates.

    ## Facts
    - [role] CTO at Acme since March 2025 [Source: Ada, 2026-11-20]
  MARKDOWN

  test "an account's first page marks it onboarded, once" do
    account = accounts(:analytical_engine)
    account.update!(onboarded_at: nil)

    freeze_time do
      account.memories.create!(creator: memberships(:ada_analytical_engine), body: JANE)
      assert_equal Time.current, account.reload.onboarded_at
    end

    travel 1.day do
      account.memories.create!(creator: memberships(:ada_analytical_engine),
        body: "---\ntitle: Acme\nkind: company\n---\nAcme builds engines.\n"
      )
      assert_operator account.reload.onboarded_at, :<, 1.hour.ago
    end
  end

  test "frontmatter fills the title, kind and aliases and the body stays as written" do
    memory = create_memory(JANE)

    assert_equal "Jane Doe", memory.title
    assert memory.person?
    assert_equal [ "Jane D.", "jane@acme.com" ], memory.aliases
    assert_equal JANE, memory.body
  end

  test "the summary is the first sentence of the first paragraph" do
    memory = create_memory(JANE)

    assert_equal "Jane is CTO at Acme and the decision-maker on infrastructure spend.",
      memory.summary
  end

  test "an abbreviation inside the first sentence does not end the summary" do
    memory = create_memory(markdown(title: "Fernhill",
      text: "Fernhill Logistics Inc. is a freight startup run by Dr. Rao in Columbus. " \
        "It has 40 people."
    )
                          )

    assert_equal "Fernhill Logistics Inc. is a freight startup run by Dr. Rao in Columbus.",
      memory.summary
  end

  test "an initial does not end the summary" do
    memory = create_memory(markdown(title: "P. Raman",
      text: "P. Raman is CTO of Fernhill. She is vegetarian."
    )
                          )

    assert_equal "P. Raman is CTO of Fernhill.", memory.summary
  end

  test "a long first sentence is cut to the summary length" do
    memory = create_memory(markdown(title: "Long", text: "word " * 100))

    assert_operator memory.summary.length, :<=, Memory::SUMMARY_LENGTH
    assert memory.summary.start_with?("word word")
  end

  test "the content digest follows the content, not the frontmatter" do
    memory = create_memory(markdown(title: "First", text: "Same text."))
    twin = create_memory(markdown(title: "Second", text: "Same text."))

    assert_equal memory.content_digest, twin.content_digest

    memory.update!(body: markdown(title: "First", text: "Different text."))
    assert_not_equal twin.content_digest, memory.content_digest
  end

  test "the slug comes from the title once and survives a rename" do
    memory = create_memory(JANE)
    assert_equal "jane-doe", memory.slug

    memory.update!(body: JANE.sub("title: Jane Doe", "title: Jane Smith"))

    assert_equal "Jane Smith", memory.reload.title
    assert_equal "jane-doe", memory.slug
  end

  test "a title in a script without a Latin transliteration keeps its own letters in the slug" do
    assert_equal "иван-петров", create_memory(markdown(title: "Иван Петров", text: "Ок.")).slug
    assert_equal "東京オフィス", create_memory(markdown(title: "東京オフィス", text: "Ok.")).slug
    assert_equal "jose-muller", create_memory(markdown(title: "José Müller", text: "Ok.")).slug
  end

  test "a taken slug gets the next free number within the account only" do
    assert_equal "acme-2", create_memory(markdown(title: "Acme", text: "Another.")).slug
    assert_equal "acme-3", create_memory(markdown(title: "ACME!", text: "A third.")).slug
    assert_equal "acme", create_memory(markdown(title: "Acme", text: "Elsewhere."),
      membership: memberships(:grace_personal)
    ).slug
  end

  test "a page without a title, with an unknown kind or with broken frontmatter is invalid" do
    untitled = build_memory("---\nkind: note\n---\nText.")
    unknown_kind = build_memory("---\ntitle: X\nkind: recipe\n---\nText.")
    broken = build_memory("---\ntitle: [unclosed\n---\nText.")

    assert_includes untitled.tap(&:validate).errors[:title], "can't be blank"
    assert_includes unknown_kind.tap(&:validate).errors[:kind], "is not included in the list"
    assert_includes broken.tap(&:validate).errors[:body], "has frontmatter that isn't valid YAML"
  end

  test "a long timeline may grow past the page limit, the rest of the page may not" do
    timeline = "## Timeline\n" + Array.new(300) { |n|
      "- **2026-01-01** | Event #{n} #{"x" * 80}\n"
    }.join
    long_timeline = build_memory(markdown(title: "Jane", text: "Jane is CTO.\n\n#{timeline}"))
    long_text = build_memory(markdown(title: "Jane", text: "x" * Memory::BODY_LENGTH_LIMIT))

    assert long_timeline.valid?
    assert_includes long_text.tap(&:validate).errors[:body].join, "too long"
  end

  test "a page shows its newest timeline lines and says how many earlier ones it holds" do
    lines = Array.new(30) { |n| "- **2026-01-01** | Event #{n}" }
    memory = build_memory(markdown(title: "Jane",
      text: "Jane is CTO.\n\n## Timeline\n#{lines.join("\n")}\n\n## Notes\nAfter."
    )
                         )

    shown = memory.with_recent_timeline(10)

    assert_equal lines.first(10), Memory.list_items_under(shown, Memory::TIMELINE_HEADING)
    assert_includes shown, "20 earlier timeline lines"
    assert_includes shown, "## Notes\nAfter."
    assert_equal memory.body, memory.with_recent_timeline(30)
  end

  test "an earlier stretch of a timeline keeps its lines when newer ones are added" do
    lines = Array.new(30) { |n| "- **2026-01-01** | Event #{n}" }
    memory = build_memory(markdown(title: "Jane",
      text: "Jane is CTO.\n\n## Timeline\n#{lines.join("\n")}"
    )
                         )

    shown = memory.with_timeline_lines(10, older: 20)
    memory.body = memory.body.sub("## Timeline\n", "## Timeline\n- **2026-02-01** | Newer\n")

    assert_equal lines[10, 10], Memory.list_items_under(shown, Memory::TIMELINE_HEADING)
    assert_includes shown, "(10 newer and 10 earlier timeline lines not shown)"
    assert_equal lines[10, 10], Memory.list_items_under(memory.with_timeline_lines(10, older: 20),
      Memory::TIMELINE_HEADING
    )
  end

  private
  def markdown(title:, text:, kind: "note")
    "---\ntitle: #{title}\nkind: #{kind}\n---\n#{text}\n"
  end

  def build_memory(body, membership: memberships(:ada_personal))
    membership.account.memories.build(creator: membership, body: body)
  end

  def create_memory(body, membership: memberships(:ada_personal))
    build_memory(body, membership: membership).tap(&:save!)
  end
end
