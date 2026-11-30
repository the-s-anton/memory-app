require "test_helper"

class Memory::VersionableTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_personal)
    @memory = @membership.account.memories.create!(creator: @membership,
      body: page("Jane Doe", "First.")
    )
  end

  test "creating a page leaves no version because there is no previous state" do
    assert_empty @memory.versions
  end

  test "each kind of edit snapshots the previous state first" do
    @memory.update!(body: page("Jane Doe", "Second."))
    @memory.update!(body: page("Jane Smith", "Second."))
    @memory.update!(body: page("Jane Smith", "Second.", kind: "person", aliases: "[J. Smith]"))

    assert_equal [
      [ "Jane Smith", "note", [], page("Jane Smith", "Second.") ],
      [ "Jane Doe", "note", [], page("Jane Doe", "Second.") ],
      [ "Jane Doe", "note", [], page("Jane Doe", "First.") ]
    ], @memory.versions.map { |version|
         [ version.title, version.kind, version.aliases, version.body ]
       }
    assert_equal [ @memory.account ], @memory.versions.map(&:account).uniq
  end

  test "saving without a content change writes no version" do
    @memory.touch
    @memory.update!(body: @memory.body)

    assert_empty @memory.versions
  end

  test "restoring a version brings its page back and keeps the full history" do
    @memory.update!(body: page("Jane Doe", "Second."))
    original = @memory.versions.sole

    @memory.restore(original, submitted_by: @membership)

    assert_equal page("Jane Doe", "First."), @memory.reload.body
    assert_equal [ page("Jane Doe", "Second."), page("Jane Doe", "First.") ],
      @memory.versions.map(&:body)
  end

  test "a version's diff shows what the next change removed and added" do
    @memory.update!(body: page("Jane Doe", "Second."))

    assert_equal [ [ :removed, "First." ], [ :added, "Second." ] ],
      @memory.versions.sole.diff.reject { |change, _| change == :unchanged }
  end

  private
  def page(title, text, kind: "note", aliases: nil)
    frontmatter = [ "title: #{title}", "kind: #{kind}", ("aliases: #{aliases}" if aliases) ].compact
    "---\n#{frontmatter.join("\n")}\n---\n#{text}\n"
  end
end
