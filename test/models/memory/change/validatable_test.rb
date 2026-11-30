require "test_helper"

class Memory::Change::ValidatableTest < ActiveSupport::TestCase
  test "a well-formed page with sourced facts and timeline lines passes" do
    assert_nil violation(page(<<~MARKDOWN))
      Jane is CTO at Acme.

      ## Facts
      - [role] CTO at Acme ([source](https://example.com/jane))
      - [preference] Written updates [Source: Ada via Claude, 2026-11-30]

      ## Relations
      - works_at [[acme]]

      ## Timeline
      - **2026-11-30** | Agreed to a pilot [Source: Ada via Claude, 2026-11-30]
    MARKDOWN
  end

  test "a submission without frontmatter can still be checked" do
    assert_nil violation("- [role] CTO at Acme [Source: Ada, 2026-11-30]")
  end

  test "frontmatter may only hold title, kind and aliases" do
    assert_rule "frontmatter_keys", "---\ntitle: Jane\nkind: person\nowner: bob\n---\nJane."
    assert_rule "frontmatter", "---\ntitle: [unclosed\n---\nJane."
  end

  test "the kind must be known" do
    assert_rule "unknown_kind", page("Rex is a dog.", kind: "animal")
  end

  test "relation lines must use a known relation" do
    assert_rule "unknown_relation", page("Jane.\n\n## Relations\n- loves [[acme]]")
  end

  test "every Facts and Timeline line needs an http link or a Source note" do
    assert_rule "missing_source", page("Jane.\n\n## Facts\n- [role] CTO at Acme")
    assert_rule "missing_source", page("Jane.\n\n## Timeline\n- **2026-11-30** | Joined Acme")
    assert_rule "missing_source",
      page("Jane.\n\n## Facts\n- [role] CTO ([source](ftp://example.com/jane))")
    assert_nil violation(page("Jane.\n\n## Notes\n- No source needed outside Facts and Timeline"))
  end

  test "a page over the size limit is rejected" do
    assert_rule "too_large", page("x" * Memory::BODY_LENGTH_LIMIT)
  end

  test "secrets are rejected and say which kind matched" do
    assert_rule "secret", page("Deploy key sk-proj-abcdefghijklmnopqrstuvwx1234.")
    assert_rule "secret", page("AWS key AKIAABCDEFGHIJKLMNOP for staging.")
    assert_rule "secret", page("The admin password: hunter2")
    assert_rule "secret", page("Card 4242 4242 4242 4242 on file.")
    assert_match(/card number/, violation(page("Card 4242-4242-4242-4242.")).message)
    assert_nil violation(page("Call +1 415 555 0100 about invoice 1234567890123."))
  end

  test "fine-grained GitHub tokens, JWTs and bearer tokens are secrets too" do
    assert_rule "secret", page("CI uses github_pat_11ABCDEFG0123456789_abcdefghijklmnopqrstuvwxyz.")
    assert_rule "secret",
      page("JWT eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dozjgNryP4J3jVmNHl0w5N_XgL0n3I")
    assert_rule "secret",
      page("Call it with Authorization: Bearer 0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d")
  end

  private
  def page(text, kind: "person")
    "---\ntitle: Jane Doe\nkind: #{kind}\n---\n#{text}\n"
  end

  def violation(markdown)
    Memory::Change.violation_in(markdown)
  end

  def assert_rule(rule, markdown)
    assert_equal rule, violation(markdown)&.rule, "Expected #{rule} for #{markdown.inspect}"
  end
end
