# Dates as words the keyword index can match, whichever way they are written. A page's
# "2026-05-14" or "14 May 2026" indexes as that day ("on20260514"), its month ("in202605") and
# its day of the year ("on0514"), so "in May 2026", "on May 14" and "May 14, 2026" all find it.
# The stemmer leaves these words whole and no prose holds them.
module Memory::DateWords
  MONTH = "(?<month>jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|" \
    "aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\\.?"
  DAY = "(?<day>\\d{1,2})(?:st|nd|rd|th)?"
  YEAR = "(?<year>\\d{4})"
  # Private-use characters around a date already read.
  HELD_START = "\u{E010}"
  HELD_STOP = "\u{E011}"
  # Most specific first: each match is blanked out before the next pattern reads the text.
  PATTERNS = [
    /(?<![\d-])(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})(?![\d-])/,
    /\b#{MONTH}\s+#{DAY},?\s+#{YEAR}\b/io,
    /\b#{DAY}\s+(?:of\s+)?#{MONTH},?\s+#{YEAR}\b/io,
    /(?<![\d-])(?<year>\d{4})-(?<month>\d{2})(?![\d-])/,
    /\b#{MONTH},?\s+#{YEAR}\b/io,
    /\b#{MONTH}\s+#{DAY}\b/io,
    /\b#{DAY}\s+(?:of\s+)?#{MONTH}\b/io
  ].freeze

  class << self
    # The words for every date in a page's text: each day's day, month and day of the year.
    def in_text(text)
      dates(text).last.flat_map do |year, month, day|
        [
          (day_word(year, month, day) if year && day),
          (month_word(year, month) if year),
          (day_of_year_word(month, day) if day)
        ]
      end.compact.uniq.join(" ")
    end

    # The query without its dates, and a word for each date as precisely as it was asked.
    def in_query(query)
      text, found = dates(query)
      words = found.map do |year, month, day|
        if year && day then day_word(year, month, day)
        elsif year then month_word(year, month)
        else day_of_year_word(month, day)
        end
      end
      [ text, words.uniq ]
    end

    # The text with each written-out date followed by its ISO form ("May 2026 (2026-05)"), so a
    # reader comparing it with pages that write dates as timelines do sees the match.
    def with_iso(text)
      each_date(text) do |written, (year, month, day)|
        if year.nil? || written.match?(PATTERNS.first) then written
        elsif day then format("%s (%04d-%02d-%02d)", written, year, month, day)
        else format("%s (%04d-%02d)", written, year, month)
        end
      end
    end

    private
    # The text with its dates blanked out, and [year, month, day] for each (year or day nil
    # when not written).
    def dates(text)
      found = []
      text = each_date(text) do |_, date|
        found << date
        " "
      end
      [ text, found ]
    end

    # The text with each date replaced by the block's answer for it. Each date is held out of
    # the text until every pattern has read it, so a less specific pattern can't match part of it.
    def each_date(text)
      answers = []
      text = PATTERNS.reduce(text) do |remaining, pattern|
        remaining.gsub(pattern) do |written|
          date = date_parts(Regexp.last_match)
          next written unless date

          answers << yield(written, date)
          "#{HELD_START}#{answers.size - 1}#{HELD_STOP}"
        end
      end
      text.gsub(/#{HELD_START}(\d+)#{HELD_STOP}/o) { answers[it[1..-2].to_i] }
    end

    def date_parts(match)
      names = match.names
      year = match[:year].to_i if names.include?("year")
      day = match[:day].to_i if names.include?("day")
      month = month_number(match[:month])
      valid = month && Date.valid_date?(year || 2000, month, day || 1)
      [ year, month, day ] if valid
    end

    def month_number(written)
      return written.to_i if written.match?(/\A\d+\z/)

      Date::ABBR_MONTHNAMES.index { it&.casecmp?(written.delete(".").first(3)) }
    end

    def day_word(year, month, day)
      format("on%04d%02d%02d", year, month, day)
    end

    def month_word(year, month)
      format("in%04d%02d", year, month)
    end

    def day_of_year_word(month, day)
      format("on%02d%02d", month, day)
    end
  end
end
