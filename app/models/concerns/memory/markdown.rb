module Memory::Markdown
  extend ActiveSupport::Concern

  FRONTMATTER = /\A---[ \t]*\r?\n(.*?)\r?\n---[ \t]*(?:\r?\n|\z)/m
  FRONTMATTER_KEYS = %w[ title kind aliases ].freeze
  HEADING = /\A[ \t]*\#{1,6}[ \t]+(.+?)[ \t#]*\z/
  LIST_ITEM = /\A[ \t]*[-*][ \t]+\S/
  FACTS_HEADING = "Facts"
  TIMELINE_HEADING = "Timeline"
  RELATIONS_HEADING = "Relations"
  # Keeps every page small enough to read, embed and diff line by line in the history view. The
  # timeline doesn't count: it only grows, so it has a limit of its own (PAGE_LENGTH_LIMIT), and
  # writers and assistants see only its newest lines.
  BODY_LENGTH_LIMIT = 20_000
  PAGE_LENGTH_LIMIT = 100_000
  # The Timeline section: its heading up to the next heading of the same or a higher level.
  TIMELINE_SECTION = /^\#{2}[ \t]+#{TIMELINE_HEADING}[ \t]*\r?\n.*?(?=^\#{1,2}[ \t]|\z)/m
  SUMMARY_LENGTH = 160
  # A sentence ends at . ! or ? before the end or a space, except after a common abbreviation
  # ("Acme Inc. is", "Dr. Rao"), after an initial ("P. Raman") or before a lowercase word.
  ABBREVIATIONS = %w[ Inc Ltd Co Corp LLC Dr Mr Mrs Ms Prof St Jr Sr vs etc e.g i.e ].freeze
  SENTENCE = /\A.+?(?<!#{ABBREVIATIONS.map do |word|
    "\\b#{Regexp.escape(word)}"
  end.join("|")}|\b[[:upper:]])[.!?](?=\s+[^[:lower:]\s]|\s*\z)/
  FALLBACK_SLUG = "memory"
  # Slugs that collide with memory routes (/memories/new would open the new-page form).
  RESERVED_SLUGS = %w[ new ].freeze
  TEMPLATE = <<~MARKDOWN
    ---
    title:
    kind: note
    aliases: []
    ---
    One sentence that sums up what this page is about.
  MARKDOWN

  included do
    validates :body, length: { maximum: PAGE_LENGTH_LIMIT }
    validate :frontmatter_must_parse, :content_within_limit

    before_validation :copy_frontmatter, if: :body_changed?
    before_validation :assign_slug, on: :create
    before_save :derive_summary_and_digest, if: :body_changed?
  end

  class_methods do
    # Latin titles transliterate to ASCII ("José Müller" -> "jose-muller"); a title in a script
    # with no transliteration (Cyrillic, CJK) keeps its own letters instead of becoming "memory".
    def slugify(text)
      slug = if I18n.transliterate(text).include?("?") && !text.include?("?")
        text.downcase.gsub(/[^\p{L}\p{N}]+/, "-").delete_prefix("-").delete_suffix("-")
      else
        text.parameterize
      end
      slug.presence || FALLBACK_SLUG
    end

    # The frontmatter of Markdown as a hash ({} without one), or nil when it isn't a YAML mapping.
    def frontmatter_of(markdown)
      yaml = markdown[FRONTMATTER, 1]
      return {} unless yaml

      parsed = YAML.safe_load(yaml)
      parsed if parsed.is_a?(Hash)
    rescue Psych::Exception
      nil
    end

    # Markdown without its frontmatter.
    def content_of(markdown)
      markdown.sub(FRONTMATTER, "")
    end

    # The Markdown with its frontmatter replaced by these keys.
    def with_frontmatter(markdown, title:, kind:, aliases:)
      yaml = {
        "title" => title,
        "kind" => kind,
        "aliases" => aliases
      }.to_yaml.delete_prefix("---\n")
      "---\n#{yaml}---\n#{content_of(markdown)}"
    end

    # The Markdown with a `- relation [[slug]]` line first under Relations, adding the section
    # before the Timeline (or at the end) when the page has none.
    def with_relation(markdown, relation, slug)
      line = "- #{relation} [[#{slug}]]\n"
      heading = /^\#{2}[ \t]+#{RELATIONS_HEADING}[ \t]*\r?\n/
      timeline = /^\#{2}[ \t]+#{TIMELINE_HEADING}[ \t]*$/
      section = "## #{RELATIONS_HEADING}\n#{line}"

      if markdown.match?(heading)
        markdown.sub(heading) { "#{it}#{line}" }
      elsif markdown.match?(timeline)
        markdown.sub(timeline) { "#{section}\n#{it}" }
      else
        "#{markdown.chomp}\n\n#{section}"
      end
    end

    def without_timeline(markdown)
      markdown.sub(TIMELINE_SECTION, "")
    end

    # The Markdown with its Timeline section holding these lines (and a closing note), added at
    # the end when the page has none.
    def with_timeline(markdown, lines, note: nil)
      section = [ "## #{TIMELINE_HEADING}", *lines, *note ].join("\n")
      if markdown.match?(TIMELINE_SECTION)
        markdown.sub(TIMELINE_SECTION) { "#{section}#{it[/\n*\z/]}" }
      elsif lines.any?
        "#{markdown.chomp}\n\n#{section}\n"
      else
        markdown
      end
    end

    # The list lines under the named `##` sections, such as every Facts and Timeline line.
    def list_items_under(markdown, *headings)
      section = nil
      content_of(markdown).lines(chomp: true).select do |line|
        section = line[HEADING, 1] if line.match?(HEADING)
        headings.include?(section) && line.match?(LIST_ITEM)
      end
    end
  end

  def frontmatter
    self.class.frontmatter_of(body.to_s)
  end

  def content
    self.class.content_of(body.to_s)
  end

  # Timeline lines are append-only: a later version of the page keeps every one of them.
  def timeline_lines
    self.class.list_items_under(body.to_s, TIMELINE_HEADING)
  end

  # The page with only its newest timeline lines (timelines are newest first) and a note saying
  # how many earlier ones it holds, for readers that can't take a long page whole.
  def with_recent_timeline(limit)
    lines = timeline_lines
    return body if lines.size <= limit

    self.class.with_timeline(body, lines.first(limit),
      note: "(#{lines.size - limit} earlier timeline lines not shown)"
    )
  end

  # The new Markdown for this page with every earlier timeline line kept under its new ones, so
  # a writer can leave out lines it was never shown.
  def keeping_timeline(markdown)
    earlier = timeline_lines
    added = self.class.list_items_under(markdown, TIMELINE_HEADING) - earlier
    self.class.with_timeline(markdown, added + earlier)
  end

  private
  def content_within_limit
    if self.class.without_timeline(body.to_s).length > BODY_LENGTH_LIMIT
      errors.add(:body, :too_long, count: BODY_LENGTH_LIMIT)
    end
  end

  def frontmatter_must_parse
    errors.add(:body, "has frontmatter that isn't valid YAML") if frontmatter.nil?
  end

  def copy_frontmatter
    attributes = frontmatter or return

    self.title = attributes["title"].to_s.strip
    self.kind = attributes["kind"].to_s.strip.downcase.presence
    self.aliases = Array(attributes["aliases"]).map { |name| name.to_s.strip }.compact_blank.uniq
  end

  def assign_slug
    self.slug = unique_slug if slug.blank? && title.present?
  end

  def unique_slug
    base = self.class.slugify(title)
    taken = account.memories.where("slug = :base OR slug LIKE :numbered",
      base: base, numbered: "#{self.class.sanitize_sql_like(base)}-%"
    ).pluck(:slug) + RESERVED_SLUGS
    return base if taken.exclude?(base)

    (2..).each { |number| return "#{base}-#{number}" if taken.exclude?("#{base}-#{number}") }
  end

  def derive_summary_and_digest
    self.summary = first_sentence.truncate(SUMMARY_LENGTH, separator: " ")
    self.content_digest = Digest::SHA256.hexdigest(content.strip)
  end

  # Headings, lists, quotes and tables are structure; the summary is the first prose paragraph.
  def first_sentence
    paragraph = content.split(/\n[ \t]*\n/).map(&:squish).find do |text|
      text.present? && !text.start_with?("#", "-", "*", ">", "|")
    end.to_s

    paragraph[SENTENCE] || paragraph
  end
end
