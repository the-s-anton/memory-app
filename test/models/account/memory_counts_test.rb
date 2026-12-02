require "test_helper"

class Account::MemoryCountsTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:ada_personal)
    @account.recount_memories
    @account.recount_memory_sources
  end

  test "pages are counted by kind as they are written, merged and archived" do
    kinds = @account.reload.memory_kind_counts.dup
    merged = @account.merged_memories_count

    jane = write("Jane Doe", "person")
    assert_equal kinds.fetch("person", 0) + 1, @account.reload.memory_kind_counts["person"]
    assert_equal @account.memories.active.count, @account.memories_count

    jane.merge_into(write("Jane D.", "person"), origin: :maintenance)
    assert_equal kinds.fetch("person", 0) + 1, @account.reload.memory_kind_counts["person"]
    assert_equal merged + 1, @account.merged_memories_count
  end

  test "sources count each distinct link that an applied change came from" do
    sources = @account.reload.memory_sources_count
    jane = write("Jane Doe", "person")

    2.times do
      @account.memory_changes.create!(origin: :mcp, memory: jane, kind: :edit, status: :applied,
        markdown: jane.body, source_url: "https://example.com/jane-#{sources}"
      )
    end
    @account.memory_changes.create!(origin: :mcp, status: :rejected,
      rejection_rule: "secret", markdown: "x",
      source_url: "https://example.com/rejected"
    )

    assert_equal sources + 1, @account.reload.memory_sources_count
  end

  test "changes are counted as they are recorded" do
    assert_difference -> { @account.reload.memory_changes_count } => 1 do
      @account.memory_changes.create!(origin: :mcp, status: :rejected, rejection_rule: "secret",
        markdown: "x"
      )
    end
  end

  test "an account with pages can be deleted" do
    user = User.create!(email_address: "leaving@example.com")
    account = user.personal_account
    account.memories.create!(creator: account.memberships.sole,
      body: "---\ntitle: Jane Doe\nkind: person\n---\nJane Doe.\n"
    )

    assert_difference -> { Memory.count } => -1 do
      account.destroy!
    end
  end

  test "an account whose pages were merged can be deleted" do
    user = User.create!(email_address: "leaving@example.com")
    account = user.personal_account
    jane, duplicate = [ "Jane Doe", "Jane D." ].map do |title|
      account.memories.create!(creator: account.memberships.sole,
        body: "---\ntitle: #{title}\nkind: note\n---\n#{title}.\n"
      )
    end
    duplicate.merge_into(jane, origin: :maintenance)

    assert_difference -> { Memory.count } => -2 do
      account.destroy!
    end
  end

  private
  def write(title, kind)
    @account.memories.create!(creator: memberships(:ada_personal),
      body: "---\ntitle: #{title}\nkind: #{kind}\n---\n#{title}.\n"
    )
  end
end
