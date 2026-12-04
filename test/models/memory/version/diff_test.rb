require "test_helper"

class Memory::Version::DiffTest < ActiveSupport::TestCase
  test "marks the lines that changed between two bodies" do
    diff = Memory::Version::Diff.new("one\ntwo\nthree", "one\n2\nthree").lines

    expected = [
      [ :unchanged, "one" ],
      [ :removed, "two" ],
      [ :added, "2" ],
      [ :unchanged, "three" ]
    ]
    assert_equal expected, diff
  end

  test "a huge rewrite falls back to a whole replacement instead of a quadratic table" do
    before = Array.new(20_000) { |i| "old #{i}" }.join("\n")
    after = Array.new(20_000) { |i| "new #{i}" }.join("\n")

    diff = Timeout.timeout(5) { Memory::Version::Diff.new("same\n#{before}\nend", "same\n#{after}\nend").lines }

    assert_equal [ :unchanged, "same" ], diff.first
    assert_equal [ :unchanged, "end" ], diff.last
    assert_equal 20_000, diff.count { |change, _| change == :removed }
    assert_equal 20_000, diff.count { |change, _| change == :added }
  end
end
