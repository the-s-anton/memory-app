# One bare score per passage, in passage order: a handful of output tokens, since the
# reranker's latency grows with what it writes far more than with what it reads.
class MemoryRerankSchema < Schematist::Schema
  array :scores, of: :integer,
    description: "One score from 0 (unrelated) to 10 (answers it) for every passage, " \
      "in passage order"
end
