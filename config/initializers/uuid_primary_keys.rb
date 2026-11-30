# Every table keyed by uuid gets a time-ordered UUIDv7 (docs/plans/ROADMAP.md,
# 2026-11-30). PostgreSQL 16 has no uuidv7(), so records assign it on create; the
# gen_random_uuid() column default only covers rows written without callbacks.
#
# SecureRandom.uuid_v7 only orders to the millisecond, but RubyLLM (and anything
# using `order(:id)`) expects ids to follow insertion order. Within a process, an id
# that would not sort after the previous one becomes the previous one plus one
# (RFC 9562 section 6.2, monotonic random).
module MonotonicUuidV7
  LOCK = Mutex.new

  def self.generate
    LOCK.synchronize do
      candidate = SecureRandom.uuid_v7.delete("-").to_i(16)
      @last = @last && candidate <= @last ? @last + 1 : candidate
      format("%032x", @last).unpack("a8a4a4a4a12").join("-")
    end
  end
end

ActiveSupport.on_load(:active_record) do
  before_create do
    key = self.class.primary_key
    if key.is_a?(String) && self.class.type_for_attribute(key).type == :uuid
      self[key] ||= MonotonicUuidV7.generate
    end
  end
end
