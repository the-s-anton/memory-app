# A line diff between two page bodies (longest common subsequence), for the history view.
class Memory::Version::Diff
  # The LCS table is quadratic in the changed region; past this many cells the changed
  # region is shown as a whole replacement so one history view cannot exhaust memory.
  TABLE_CELL_LIMIT = 250_000

  def initialize(before, after)
    @before = before.lines(chomp: true)
    @after = after.lines(chomp: true)
  end

  # [change, line] pairs in page order; change is :unchanged, :removed or :added.
  def lines
    prefix = common_prefix_size
    suffix = common_suffix_size(prefix)
    before = @before[prefix...(@before.size - suffix)]
    after = @after[prefix...(@after.size - suffix)]

    unchanged(@before.first(prefix)) + changed(before, after) + unchanged(@before.last(suffix))
  end

  private
  def common_prefix_size
    limit = [ @before.size, @after.size ].min
    (0...limit).find { |i| @before[i] != @after[i] } || limit
  end

  def common_suffix_size(prefix)
    limit = [ @before.size, @after.size ].min - prefix
    (0...limit).find { |i| @before[-1 - i] != @after[-1 - i] } || limit
  end

  def unchanged(lines)
    lines.map { |line| [ :unchanged, line ] }
  end

  def changed(before, after)
    return replaced(before, after) if (before.size + 1) * (after.size + 1) > TABLE_CELL_LIMIT

    lengths = common_lengths(before, after)
    i = j = 0
    changes = []

    while i < before.size && j < after.size
      if before[i] == after[j]
        changes << [ :unchanged, before[i] ]
        i += 1
        j += 1
      elsif lengths[i + 1][j] >= lengths[i][j + 1]
        changes << [ :removed, before[i] ]
        i += 1
      else
        changes << [ :added, after[j] ]
        j += 1
      end
    end

    changes + replaced(before[i..], after[j..])
  end

  def replaced(before, after)
    before.map { |line| [ :removed, line ] } + after.map { |line| [ :added, line ] }
  end

  def common_lengths(before, after)
    lengths = Array.new(before.size + 1) { Array.new(after.size + 1, 0) }
    (before.size - 1).downto(0) do |i|
      (after.size - 1).downto(0) do |j|
        lengths[i][j] =
          before[i] == after[j] ? lengths[i + 1][j + 1] + 1 : [
            lengths[i + 1][j],
            lengths[i][j + 1]
          ].max
      end
    end
    lengths
  end
end
