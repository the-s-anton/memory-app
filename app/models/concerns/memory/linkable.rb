module Memory::Linkable
  extend ActiveSupport::Concern

  REFERENCE = /\[\[([^\[\]\n]+)\]\]/
  RELATION_LINE = Regexp.new(
    "^[ \t]*[-*][ \t]+(#{Regexp.union(Memory::Link::RELATIONS.values).source})[ \t]+" \
    "#{REFERENCE.source}[ \t]*$"
  )

  included do
    has_many :links, foreign_key: :source_id, inverse_of: :source, dependent: :delete_all
    has_many :backlinks, class_name: "Memory::Link", foreign_key: :target_id, inverse_of: :target

    after_save :rebuild_links, if: :saved_change_to_body?
    after_create :resolve_links_to_slug
  end

  # [relation, target slug] pairs: `- relation [[slug]]` lines, then inline `[[slug]]` as mentions.
  def parsed_links
    relations = content.scan(RELATION_LINE).map { |relation, reference| [ relation, reference ] }
    mentions = content.gsub(RELATION_LINE, "").scan(REFERENCE).map do |(reference)|
      [ "mentions", reference ]
    end

    (relations + mentions)
      .map { |relation, reference| [ relation, self.class.slugify(reference) ] }
      .uniq
      .reject { |_, target_slug| target_slug == slug }
  end

  private
  def rebuild_links
    pairs = parsed_links
    targets = account.memories.where(slug: pairs.map(&:last)).pluck(:slug, :id).to_h

    links.parsed.delete_all
    pairs.each do |relation, target_slug|
      links.create!(account: account, relation: relation, target_slug: target_slug,
        target_id: targets[target_slug]
      )
    end
    links.reset
  end

  def resolve_links_to_slug
    Memory::Link.unresolved.where(account: account, target_slug: slug).update_all(target_id: id)
  end
end
