# The weighted words of a skill's name, description and body (Skill::Searchable keeps it
# current), so search reads a GIN index instead of building a tsvector per skill per query.
class AddSearchDocumentToSkills < ActiveRecord::Migration[8.1]
  def up
    add_column :skills, :search_document, :tsvector
    execute <<~SQL.squish
      UPDATE skills SET search_document =
        setweight(to_tsvector('english', unaccent(replace(name, '-', ' '))), 'A') ||
        setweight(to_tsvector('english', unaccent(description)), 'B') ||
        setweight(to_tsvector('english', unaccent(body)), 'C')
    SQL
    change_column_null :skills, :search_document, false
    add_index :skills, :search_document, using: :gin
    # Skills saved before search embeds them in the background, as every later save does.
    Skill.reset_column_information
    Skill.find_each { |skill| Skills::EmbedJob.perform_later(skill) }
  end

  def down
    remove_column :skills, :search_document
  end
end
