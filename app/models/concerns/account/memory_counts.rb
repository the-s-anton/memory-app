# The dashboard's counts live on the account so pages read them without counting rows. They are
# recounted after the writes that can change them, not incremented, so merges, archives and
# kind changes can never make them drift. Changes use a plain counter cache. Each recount also
# retakes today's snapshot for analytics.
module Account::MemoryCounts
  extend ActiveSupport::Concern

  def memories_count
    memory_kind_counts.values.sum
  end

  def recount_memories
    update_columns(memory_kind_counts: memories.active.group(:kind).count,
      merged_memories_count: memories.merged.count
    )
    Account::MemoryDay.snapshot(self)
  end

  def recount_memory_sources
    update_columns(
      memory_sources_count: memory_changes.applied.with_source.distinct.count(:source_url)
    )
  end
end
