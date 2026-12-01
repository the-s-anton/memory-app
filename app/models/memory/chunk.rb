# One ~150-word passage of a page with its embedding. Semantic search ranks a page by its
# closest chunk, so a fact deep inside a long page is not diluted by the rest of it.
class Memory::Chunk < ApplicationRecord
  include Splittable

  has_neighbors :embedding, dimensions: Memory::EMBEDDING_DIMENSIONS

  belongs_to :account, default: -> { memory.account }
  belongs_to :memory
end
