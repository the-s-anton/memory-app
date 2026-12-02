class Memory::Version < ApplicationRecord
  belongs_to :memory
  belongs_to :account
  belongs_to :change, class_name: "Memory::Change", optional: true

  # The page as the change that replaced this version left it.
  def replacement_body
    memory.versions.where(self.class.arel_table[:id].gt(id)).last&.body || memory.body
  end

  def diff(replacement = replacement_body)
    Memory::Version::Diff.new(body, replacement).lines
  end
end
