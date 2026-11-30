class MemoryChangeSchema < Schematist::Schema
  string :decision, enum: Memory::Change::DECISIONS,
    description: "create a new page, append to or edit one candidate page, or reject the submission"
  string :target_slug, description: "The candidate page's slug for append or edit; empty otherwise"
  string :markdown,
    description: "The complete page after the change, with frontmatter; empty for reject"
  string :reason, description: "One sentence on what changed and why, or why it was rejected"
  number :confidence, minimum: 0, maximum: 1, description: "How sure you are of this decision"
end
