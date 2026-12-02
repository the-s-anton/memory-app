class MemoryChangeSchema < Schematist::Schema
  string :decision, enum: Memory::Change::DECISIONS,
    description: "create a new page, append to or edit one candidate page, or reject the submission"
  string :target_slug, description: "The candidate page's slug for append or edit; empty otherwise"
  string :markdown,
    description: "For create only: the complete new page, with frontmatter; empty otherwise"
  array :replacements,
    description: "For edit: text on the candidate page to change; empty otherwise" do
    object do
      string :find, description: "Text copied exactly from the candidate page, found there once"
      string :replace, description: "What replaces it; empty removes it (a whole line goes)"
    end
  end
  array :additions, description: "For append or edit: new lines; empty otherwise" do
    object do
      string :section, enum: Memory::LINE_SECTIONS, description: "The section the line goes in"
      string :line, description: "One list line in that section's format, starting with \"- \""
    end
  end
  string :reason, description: "One sentence on what changed and why, or why it was rejected"
  number :confidence, minimum: 0, maximum: 1, description: "How sure you are of this decision"
end
