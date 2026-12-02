require "test_helper"

class Account::MemoryDayTest < ActiveSupport::TestCase
  setup do
    @account = accounts(:ada_personal)
    @membership = memberships(:ada_personal)
  end

  test "each day keeps how many pages and facts memory holds, and which facts link to a source" do
    write("Jane Doe", <<~FACTS)
      ## Facts
      - CTO at Acme ([source](https://example.com/jane))
      - ~~Lives in Paris~~ [Source: Jane via chat, 2026-01-02]
      - Lives in London [Source: Jane via chat, 2026-03-04]
    FACTS

    today = @account.memory_days.find_by!(date: Date.current)
    assert_equal [ 2, 2, 1, 1 ],
      [ today.pages, today.facts, today.linked_facts, today.superseded_facts ],
      "struck-through facts were replaced by newer ones and aren't counted as current"
  end

  test "pages no change has touched for months are counted as stale" do
    travel_to Memory::STALE_AFTER.ago - 1.day do
      write("Old Corp", "Old news.")
    end
    @account.recount_memories

    assert_equal 1, @account.memory_days.find_by!(date: Date.current).stale_pages
  end

  test "settled changes are tallied by outcome, and rejections by the rule they broke" do
    jane = write("Jane Doe", "Jane is CTO.")
    change(kind: :create, memory: jane, status: :applied)
    change(status: :rejected, rejection_rule: "secret")
    change(status: :rejected, rejection_rule: "secret")
    change(status: :rejected, rejection_rule: "declined")
    change(kind: :merge, memory: jane, status: :applied, origin: :maintenance)
    jane.merge_into(write("Jane D.", "Jane."), origin: :maintenance)

    today = @account.memory_days.find_by!(date: Date.current)
    assert_equal [ 1, 3, 1, 0 ], [ today.saved, today.rejected, today.merged, today.retired ],
      "the archive that completes a merge is part of the merge, not a retired page"
    assert_equal({ "secret" => 2, "declined" => 1 }, today.rejections)
  end

  test "a change is tallied once, when it settles" do
    pending = @account.memory_changes.create!(origin: :mcp, markdown: "Jane is CTO.")
    assert_not @account.memory_days.exists?(rejected: 1..)

    pending.reject(:missing_source, "No source")
    pending.update!(decision_reason: "missing_source: still no source")

    assert_equal 1, @account.memory_days.find_by!(date: Date.current).rejected
  end

  private
  def write(title, text)
    @account.memories.create!(creator: @membership,
      body: "---\ntitle: #{title}\nkind: person\n---\n#{text}\n"
    )
  end

  def change(origin: :mcp, **attributes)
    @account.memory_changes.create!(origin:, submitted_by: @membership, markdown: "Facts.",
      **attributes
    )
  end
end
