module Memory::Markdown
  extend ActiveSupport::Concern

  FRONTMATTER = /\A---[ \t]*\r?\n(.*?)\r?\n---[ \t]*(?:\r?\n|\z)/m
  FRONTMATTER_KEYS = %w[ title kind aliases ].freeze
  HEADING = /\A[ \t]*\#{1,6}[ \t]+(.+?)[ \t#]*\z/
  LIST_ITEM = /\A[ \t]*[-*][ \t]+\S/
  FACTS_HEADING = "Facts"
  TIMELINE_HEADING = "Timeline"
  RELATIONS_HEADING = "Relations"
  # The sections a writer adds lines to, in the order a page holds them.
  LINE_SECTIONS = [ FACTS_HEADING, RELATIONS_HEADING, TIMELINE_HEADING ].freeze
  # A writer's change that doesn't fit the page it targets.
  PatchMismatch = Class.new(StandardError)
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

    # The Markdown with each `find` text replaced by its `replace` (an empty replacement of a
    # whole line removes the line), then each line added to its section: Facts and Relations at
    # the end, Timeline first, since timelines are newest first. A missing section is added in
    # Facts, Relations, Timeline order. Lines the page already holds aren't added twice.
    def patched(markdown, replacements: [], additions: [])
      replaced = replacements.reduce(markdown) do |text, replacement|
        replaced_once(text, replacement.fetch(:find), replacement.fetch(:replace))
      end
      additions.reduce(replaced) do |text, addition|
        with_line(text, addition.fetch(:section), addition.fetch(:line))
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

    private
    def replaced_once(text, find, replace)
      if find.strip.empty? || text.scan(find).size != 1
        raise PatchMismatch, "#{find.truncate(80).inspect} isn't on the page exactly once"
      end

      whole_line = /^[ \t]*#{Regexp.escape(find.strip)}[ \t]*(?:\r?\n|\z)/
      if replace.empty? && text.match?(whole_line)
        text.sub(whole_line, "")
      else
        text.sub(find) { replace }
      end
    end

    def with_line(text, section, line)
      line = line.strip
      unless section.in?(LINE_SECTIONS)
        raise PatchMismatch,
          "#{section.inspect} isn't a section lines go in"
      end
      unless line.match?(LIST_ITEM)
        raise PatchMismatch,
          "#{line.truncate(80).inspect} isn't a list line"
      end
      return text if content_of(text).lines.map(&:strip).include?(line)

      heading = /^\#{2}[ \t]+#{section}[ \t]*\r?\n/
      if section == TIMELINE_HEADING && text.match?(heading)
        text.sub(heading) { "#{it}#{line}\n" }
      elsif text.match?(heading)
        body = /^\#{2}[ \t]+#{section}[ \t]*\r?\n.*?(?=^\#{1,2}[ \t]|\z)/m
        text.sub(body) { "#{it.rstrip}\n#{line}\n#{"\n" unless $~.post_match.empty?}" }
      else
        with_section(text, section, line)
      end
    end

    def with_section(text, section, line)
      later = LINE_SECTIONS.drop(LINE_SECTIONS.index(section) + 1).map do |heading|
        /^\#{2}[ \t]+#{heading}[ \t]*$/
      end
      following = later.find { |heading| text.match?(heading) }
      block = "## #{section}\n#{line}\n"
      if following
        text.sub(following) { "#{block}\n#{it}" }
      else
        "#{text.rstrip}\n\n#{block}"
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
    with_timeline_lines(limit)
  end

  # The page with `limit` timeline lines: the newest, or the newest of its `older` oldest lines.
  # Counting from the oldest line keeps a stretch the same while new lines are added on top, so
  # a reader can page back through a long timeline. A note says how many lines it leaves out.
  def with_timeline_lines(limit, older: nil)
    lines = timeline_lines
    older = lines.size if older.nil? || older > lines.size
    shown = lines.last(older).first(limit)
    return body if shown.size == lines.size

    hidden = { "newer" => lines.size - older, "earlier" => older - shown.size }
      .select { |_, count| count.positive? }.map { |side, count| "#{count} #{side}" }
    self.class.with_timeline(body, shown,
      note: "(#{hidden.join(" and ")} timeline lines not shown)"
    )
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
