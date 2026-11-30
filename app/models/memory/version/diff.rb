# A line diff between two page bodies (longest common subsequence), for the history view.
class Memory::Version::Diff
  def initialize(before, after)
    @before = before.lines(chomp: true)
    @after = after.lines(chomp: true)
  end

  # [change, line] pairs in page order; change is :unchanged, :removed or :added.
  def lines
    lengths = common_lengths
    i = j = 0
    changes = []

    while i < @before.size && j < @after.size
      if @before[i] == @after[j]
        changes << [ :unchanged, @before[i] ]
        i += 1
        j += 1
      elsif lengths[i + 1][j] >= lengths[i][j + 1]
        changes << [ :removed, @before[i] ]
        i += 1
      else
        changes << [ :added, @after[j] ]
        j += 1
      end
    end

    changes + @before[i..].map { |line| [ :removed, line ] } + @after[j..].map do |line|
      [ :added, line ]
    end
  end

  private
  def common_lengths
    lengths = Array.new(@before.size + 1) { Array.new(@after.size + 1, 0) }
    (@before.size - 1).downto(0) do |i|
      (@after.size - 1).downto(0) do |j|
        lengths[i][j] =
@before[i] == @after[j] ? lengths[i + 1][j + 1] + 1 : [ lengths[i + 1][j], lengths[i][j + 1] ].max
      end
    end
    lengths
  end
end
