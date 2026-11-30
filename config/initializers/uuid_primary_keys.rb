# Every table keyed by uuid gets a time-ordered UUIDv7 (docs/plans/ROADMAP.md,
# 2026-11-30). PostgreSQL 16 has no uuidv7(), so records assign it on create; the
# gen_random_uuid() column default only covers rows written without callbacks.
ActiveSupport.on_load(:active_record) do
  before_create do
    key = self.class.primary_key
    if key.is_a?(String) && self.class.type_for_attribute(key).type == :uuid
      self[key] ||= SecureRandom.uuid_v7
    end
  end
end
