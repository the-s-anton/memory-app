# Splits page text into ~300-word chunks on the coarsest boundary that fits: paragraphs, then
# lines, sentences, clauses and finally words. Adjacent pieces merge up to 1.5 times the target,
# and every chunk after the first opens with the previous chunk's last ~50 words (from a
# sentence start), so a fact cut at a boundary is still whole in one chunk.
#
# Adapted from GBrain's recursive chunker, src/core/chunkers/recursive.ts
# (github.com/garrytan/gbrain). Copyright (c) 2026 Garry Tan, MIT License.
module Memory::Chunk::Splittable
  extend ActiveSupport::Concern

  TARGET_WORDS = 150
  MERGE_LIMIT = (TARGET_WORDS * 1.5).ceil
  OVERLAP_WORDS = 50
  # Bounds a chunk with few spaces (a URL list, a pasted blob) well inside the embedding window.
  MAX_CHARS = 6_000
  DELIMITERS = [
    [ "\n\n" ],
    [ "\n" ],
    [ ". ", "! ", "? ", ".\n", "!\n", "?\n" ],
    [ "; ", ": ", ", " ]
  ].map { |delimiters| /.*?(?:#{Regexp.union(delimiters).source})|.+\z/m }.freeze
  SENTENCE_START = /[.!?]\s+/
  HEADING = /\A#+ [^\n]*\s*\z/

  class_methods do
    def split(text)
      return [] if text.blank?

      chunks = if word_count(text) <= TARGET_WORDS
        [ text ]
      else
        with_overlap(merge(headings_leading(pieces(text, 0))))
      end
      chunks.map(&:strip).flat_map { |chunk| chunk.scan(/.{1,#{MAX_CHARS}}/m) }
    end

    private
    def pieces(text, level)
      return text.scan(/\S+\s*/).each_slice(TARGET_WORDS).map(&:join) if level == DELIMITERS.size

      parts = text.scan(DELIMITERS[level]).reject(&:blank?)
      return pieces(text, level + 1) if parts.size <= 1

      parts.flat_map { |part| word_count(part) > TARGET_WORDS ? pieces(part, level + 1) : [ part ] }
    end

    # A heading travels with the text after it, so no chunk ends on a heading.
    def headings_leading(pieces)
      pieces.slice_after { |piece| !piece.match?(HEADING) }.map(&:join)
    end

    def merge(pieces)
      pieces.each_with_object([]) do |piece, chunks|
        if chunks.any? && chunks.last[:words] + word_count(piece) <= MERGE_LIMIT
          chunks.last[:text] += piece
          chunks.last[:words] += word_count(piece)
        else
          chunks << { text: piece, words: word_count(piece) }
        end
      end.pluck(:text)
    end

    def with_overlap(chunks)
      chunks.each_with_index.map do |chunk, index|
        index.zero? ? chunk : trailing_context(chunks[index - 1]) + chunk
      end
    end

    # The previous chunk's last words, starting after a sentence end when one is close enough.
    def trailing_context(text)
      words = text.scan(/\S+\s*/)
      return "" if words.size <= OVERLAP_WORDS

      trailing = words.last(OVERLAP_WORDS).join
      sentence = trailing.match(SENTENCE_START)
      if sentence && sentence.begin(0) < trailing.length / 2 && sentence.post_match.present?
        sentence.post_match
      else
        trailing
      end
    end

    def word_count(text)
      text.split.size
    end
  end
end
