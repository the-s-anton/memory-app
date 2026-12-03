# One ~150-word passage of a skill with its embedding (Skill::Searchable). Search matches a
# skill by its closest passage, so a long skill is found by the part that fits the query.
class Skill::Chunk < ApplicationRecord
  has_neighbors :embedding, dimensions: Memory::EMBEDDING_DIMENSIONS

  belongs_to :account, default: -> { skill.account }
  belongs_to :skill
end
