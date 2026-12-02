# A skill's text before a save replaced it, and the member whose assistant made that save.
class Skill::Version < ApplicationRecord
  belongs_to :skill
  belongs_to :editor, class_name: "Membership", optional: true

  # The line diff from this version to the text that replaced it.
  def diff(replacement)
    Memory::Version::Diff.new(body, replacement).lines
  end
end
