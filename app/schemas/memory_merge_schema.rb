class MemoryMergeSchema < Schematist::Schema
  boolean :same_subject, description: "true only when both pages describe the same subject"
  number :confidence, minimum: 0, maximum: 1, description: "How sure you are that they are the same"
  string :merged_markdown,
    description: "The one page combining both, with frontmatter, when they are the same " \
      "subject; empty otherwise"
  string :reason, description: "One sentence on why they are or aren't the same subject"
end
