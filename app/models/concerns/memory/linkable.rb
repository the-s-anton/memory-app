module Memory::Linkable
  extend ActiveSupport::Concern

  REFERENCE = /\[\[([^\[\]\n]+)\]\]/
  RELATION_LINE = Regexp.new(
    "^[ \t]*[-*][ \t]+(#{Regexp.union(Memory::Link::RELATIONS.values).source})[ \t]+" \
    "#{REFERENCE.source}[ \t]*$"
  )

  # Pages whose title, written in another page's text, links them as GBrain's mention links do
  # (gbrain extract links --by-mention). Shorter titles are too often ordinary words.
  NAMED_KINDS = %w[ person company project ].freeze
  NAME_LENGTH_MINIMUM = 4

  included do
    has_many :links, foreign_key: :source_id, inverse_of: :source, dependent: :delete_all
    has_many :backlinks, class_name: "Memory::Link", foreign_key: :target_id, inverse_of: :target

    after_save :rebuild_links, if: :saved_change_to_body?
    after_create :resolve_links_to_slug
    after_create :link_pages_naming_this, if: :nameable?
  end

  class_methods do
    # Slug => page id for the slugs that exist, a merged page standing in for its replacement.
    def resolve_slugs(slugs)
      where(slug: slugs).pluck(:slug, Arel.sql("COALESCE(merged_into_id, id)")).to_h
    end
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

  # True when this page's text names the title as a whole phrase, in any letter case.
  def names?(title)
    content.match?(/(?<![\p{L}\p{N}])#{Regexp.escape(title)}(?![\p{L}\p{N}])/i)
  end

  private
  def nameable?
    kind.in?(NAMED_KINDS) && title.length >= NAME_LENGTH_MINIMUM
  end

  def rebuild_links
    pairs = parsed_links
    targets = account.memories.resolve_slugs(pairs.map(&:last))

    links.where(origin: %i[ parsed named ]).delete_all
    pairs.reject { |_, target_slug| targets[target_slug] == id }.each do |relation, target_slug|
      links.create!(account: account, relation: relation, target_slug: target_slug,
        target_id: targets[target_slug]
      )
    end
    linked = pairs.map(&:last)
    named_pages.reject { |page| page.slug.in?(linked) }.each do |page|
      links.create!(account: account, relation: :mentions, origin: :named, target_slug: page.slug,
        target: page
      )
    end
    links.reset
  end

  # The people, companies and projects this page names, found by a substring scan of the
  # account's titles and then checked as whole words.
  def named_pages
    account.memories.active.where(kind: NAMED_KINDS).where.not(id: id)
      .where("length(title) >= ?", NAME_LENGTH_MINIMUM)
      .where("strpos(?, lower(title)) > 0", content.downcase)
      .select(:id, :slug, :title).select { |page| names?(page.title) }
  end

  def link_pages_naming_this
    account.memories.active.where.not(id: id)
      .where("search_document @@ phraseto_tsquery(?, unaccent(?))",
        Memory::SEARCH_DICTIONARY, title
      )
      .where("strpos(lower(body), ?) > 0", title.downcase)
      .where.not(id: Memory::Link.where(target_slug: slug, relation: :mentions).select(:source_id))
      .find_each.select { |page| page.names?(title) }.each do |page|
        page.links.create!(account: account, relation: :mentions, origin: :named, target_slug: slug,
          target: self
        )
      end
  end

  def resolve_links_to_slug
    Memory::Link.unresolved.where(account: account, target_slug: slug).update_all(target_id: id)
  end
end
