require "test_helper"

class Memory::ChunkTest < ActiveSupport::TestCase
  test "a short page is one chunk" do
    assert_equal [ "Acme builds analytical engines." ],
      Memory::Chunk.split("Acme builds analytical engines.\n")
  end

  test "a long page splits on paragraph and sentence boundaries into bounded chunks" do
    sections = (1..12).map do |number|
      "## Section #{number}\n\n" + (1..8).map { |sentence| fact(number, sentence) }.join(" ")
    end
    text = sections.join("\n\n")

    chunks = Memory::Chunk.split(text)

    assert_operator chunks.size, :>, 2
    chunks.each do |chunk|
      assert_operator words(chunk), :<=, Memory::Chunk::MERGE_LIMIT + Memory::Chunk::OVERLAP_WORDS
      assert_match(/[.!?]\z/, chunk, "chunks end on a sentence, not mid-fact")
    end
    sentences = text.scan(/[^.\n]+\./).map(&:strip)
    sentences.each do |sentence|
      assert chunks.any? { |chunk| chunk.include?(sentence) }, "#{sentence} is in no chunk"
    end
  end

  test "each chunk after the first repeats the end of the one before" do
    text = (1..40).map { |number| "#{fact(number, 1)} #{fact(number, 2)}" }.join("\n\n")

    first, second = Memory::Chunk.split(text)

    overlap = second.split("\n\n").first
    assert first.end_with?(overlap), "the second chunk opens with the first chunk's last sentence"
  end

  test "a paragraph with no punctuation still splits by words" do
    text = ([ "word" ] * 1_000).join(" ")

    chunks = Memory::Chunk.split(text)

    assert_operator chunks.size, :>=, 3
    assert chunks.all? { |chunk| words(chunk) <= Memory::Chunk::MERGE_LIMIT + Memory::Chunk::OVERLAP_WORDS }
  end

  private
  def fact(section, sentence)
    "Fact #{section}-#{sentence} says the warehouse in region #{section} ships " \
      "#{sentence} pallets of spare parts every morning before the carriers arrive."
  end

  def words(text)
    text.split.size
  end
end
