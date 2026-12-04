# The write rules every submission and every writer answer must pass, checked without an LLM.
module Memory::Change::Validatable
  extend ActiveSupport::Concern

  Violation = Data.define(:rule, :message) do
    def to_s = "#{rule}: #{message}"
  end

  RELATION_LINE = /^[ \t]*[-*][ \t]+([a-z][a-z_]*)[ \t]+\[\[[^\[\]\n]+\]\][ \t]*$/
  SOURCE = %r{\]\(https?://[^\s)]+\)|\[Source:[^\]\n]+\]}i
  SECRET_PATTERNS = {
    "an API key" => Regexp.union(
      /\b(?:sk|rk|pk)[-_](?:live[-_]|test[-_]|proj[-_])?[A-Za-z0-9_-]{20,}/,
      /\bAKIA[0-9A-Z]{16}\b/,
      /\bgh[pousr]_[A-Za-z0-9]{30,}/,
      /\bgithub_pat_[A-Za-z0-9_]{22,}/,
      /\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}/,
      /\bBearer[ \t]+[A-Za-z0-9._~+\/-]{20,}=*/,
      /\bxox[abposr]-[A-Za-z0-9-]{10,}/,
      /\bAIza[0-9A-Za-z_-]{35}/,
      /-----BEGIN [A-Z ]*PRIVATE KEY-----/,
      /\b(?:api[_ -]?key|secret|access[_ -]?token)\b\s*[:=]\s*\S{12,}/i
    ),
    "a password" => /\b(?:password|passwd|passcode|pwd)\b\s*[:=]\s*\S+/i
  }.freeze
  CARD_NUMBER = /(?<!\d)(?:\d[ -]?){12,18}\d(?!\d)/
  REDACTED = "[REDACTED]"

  class_methods do
    # The first write rule the Markdown breaks, or nil when it passes them all.
    def violation_in(markdown)
      submission_violation_in(markdown) || frontmatter_violation(markdown) ||
        relation_violation(markdown) || source_violation(markdown)
    end

    # The rules a submission the writer will rewrite must already meet: size and no secrets. Its
    # shape (frontmatter keys, sources, relations) is the writer's job, checked on what it returns.
    def submission_violation_in(markdown)
      if Memory.without_timeline(markdown).length > Memory::BODY_LENGTH_LIMIT ||
          markdown.length > Memory::PAGE_LENGTH_LIMIT
        return violation(:too_large,
          "Pages are limited to #{Memory::BODY_LENGTH_LIMIT} characters besides their timeline"
        )
      end

      secret_violation(markdown)
    end

    # The Markdown with every secret-looking match replaced, so a rejected secret isn't kept.
    def without_secrets(markdown)
      redacted = SECRET_PATTERNS.values.reduce(markdown) do |text, pattern|
        text.gsub(pattern, REDACTED)
      end
      redacted.gsub(CARD_NUMBER) { |number| luhn_valid?(number) ? REDACTED : number }
    end

    # The secret rule alone, for text besides the Markdown (a target slug, a source link).
    def secret_violation(markdown)
      kind = SECRET_PATTERNS.find { |_, pattern| markdown.match?(pattern) }&.first
      kind ||= "a card number" if markdown.scan(CARD_NUMBER).any? { |number| luhn_valid?(number) }
      violation(:secret, "This looks like #{kind}; memory never stores secrets") if kind
    end

    private
    def violation(rule, message)
      Violation.new(rule.to_s, message)
    end

    def luhn_valid?(number)
      digits = number.delete("^0-9").chars.map(&:to_i).reverse
      sum = digits.each_with_index.sum do |digit, index|
        index.odd? ? (digit * 2).digits.sum : digit
      end
      (sum % 10).zero?
    end

    def frontmatter_violation(markdown)
      frontmatter = Memory.frontmatter_of(markdown)
      if frontmatter.nil?
        return violation(:frontmatter,
          "The frontmatter isn't a valid YAML mapping"
        )
      end

      extra_keys = frontmatter.keys.map(&:to_s) - Memory::FRONTMATTER_KEYS
      if extra_keys.any?
        violation(:frontmatter_keys,
          "Frontmatter holds only #{Memory::FRONTMATTER_KEYS.to_sentence}, " \
          "not #{extra_keys.to_sentence}"
        )
      elsif frontmatter.key?("kind") && Memory::KINDS.values.exclude?(frontmatter["kind"].to_s.strip.downcase)
        violation(:unknown_kind,
          "Kind is one of #{Memory::KINDS.values.to_sentence(last_word_connector: " or ")}"
        )
      end
    end

    def relation_violation(markdown)
      unknown = Memory.content_of(markdown).scan(RELATION_LINE).flatten - Memory::Link::RELATIONS.values
      if unknown.any?
        violation(:unknown_relation, "#{unknown.uniq.to_sentence} isn't a relation; use " \
          "#{Memory::Link::RELATIONS.values.to_sentence(last_word_connector: " or ")}"
        )
      end
    end

    def source_violation(markdown)
      unsourced = Memory.list_items_under(markdown, Memory::FACTS_HEADING, Memory::TIMELINE_HEADING)
        .reject { |line| line.match?(SOURCE) }
      if unsourced.any?
        violation(:missing_source,
          "Every Facts and Timeline line ends with a ([source](https://...)) link or a " \
          "[Source: who via where, date] note; missing on: #{unsourced.first.strip}"
        )
      end
    end
  end
end
