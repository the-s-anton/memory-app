# What nightly maintenance decided about two pages that looked alike, so the pair isn't sent to
# the model again until its evidence (kind, titles, identifiers) changes. GBrain keeps "different"
# decisions the same way, keyed by what the pages say about identity.
class Memory::PairDecision < ApplicationRecord
  OUTCOMES = { merged: "merged", related: "related", distinct: "distinct" }.freeze

  enum :outcome, OUTCOMES, prefix: true, validate: true

  belongs_to :account
  belongs_to :memory
  belongs_to :other_memory, class_name: "Memory"

  validates :evidence_digest, :reason, presence: true

  def self.evidence_digest(*pages)
    evidence = pages.sort_by(&:id).map { |page| [ page.kind, page.title, page.identifiers.sort ] }
    Digest::SHA256.hexdigest(evidence.to_json)
  end

  def self.decided?(*pages)
    first, second = pages.sort_by(&:id)
    exists?(memory: first, other_memory: second, evidence_digest: evidence_digest(*pages))
  end

  def self.record(*pages, outcome:, reason:)
    first, second = pages.sort_by(&:id)
    find_or_initialize_by(memory: first, other_memory: second)
      .update!(outcome:, reason:, evidence_digest: evidence_digest(*pages))
  end
end
