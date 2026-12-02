# The starter skills anyone can add to an account, one SKILL.md each in config/skills. Each
# tells the assistant to look up the team's own way in memory first, so one generic skill fits
# teams whose tools and checklists differ.
module Skill::Library
  DIRECTORY = Rails.root.join("config/skills")

  Entry = Data.define(:name, :description, :category, :body)

  class << self
    def all
      @all ||= DIRECTORY.glob("*.md").sort.map { |path| entry_from(path) }.freeze
    end

    def find(name)
      all.find { |entry| entry.name == name } || raise(ActiveRecord::RecordNotFound)
    end

    private
    def entry_from(path)
      markdown = path.read
      frontmatter = Memory.frontmatter_of(markdown)
      Entry.new(name: path.basename(".md").to_s, description: frontmatter.fetch("description"),
        category: frontmatter.fetch("category"),
        body: Memory.content_of(markdown).strip
      )
    end
  end
end
