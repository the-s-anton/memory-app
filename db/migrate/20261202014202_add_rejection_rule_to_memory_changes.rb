# A rejected change names the rule it broke, so analytics can say why saves were turned away.
# Earlier rejections carry the rule at the start of their reason, or were the writer declining.
class AddRejectionRuleToMemoryChanges < ActiveRecord::Migration[8.1]
  RULES = %w[
    busy_page
    frontmatter
    frontmatter_keys
    invalid_output
    invalid_page
    low_confidence
    missing_source
    provider_error
    provider_unavailable
    secret
    too_large
    unknown_kind
    unknown_relation
  ].freeze

  def up
    add_column :memory_changes, :rejection_rule, :string
    execute <<~SQL
      UPDATE memory_changes SET rejection_rule = CASE
        WHEN substring(decision_reason FROM '^([a-z_]+): ') IN (#{RULES.map { "'#{it}'" }.join(", ")})
          THEN substring(decision_reason FROM '^([a-z_]+): ')
        ELSE 'declined' END
      WHERE status = 'rejected'
    SQL
  end

  def down
    remove_column :memory_changes, :rejection_rule
  end
end
