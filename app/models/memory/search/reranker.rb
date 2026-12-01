# Reorders search candidates by a model's relevance score for each candidate's best passage:
# a second, slower look at the top candidates that hybrid fusion found, as GBrain does with a
# cross-encoder (src/core/search/rerank.ts). It fails open: on a provider error or an answer
# that doesn't score every passage, the fused order stands.
class Memory::Search::Reranker
  InvalidAnswer = Class.new(StandardError)

  # Search runs in web requests and the write budget; a slow reranker is skipped, not waited for.
  TIMEOUT = 5
  PASSAGE_LENGTH = 2_000

  def self.enabled?
    model.present?
  end

  def self.model
    Rails.configuration.x.memory_rerank_model
  end

  # passages: { id => text } in fused order.
  def initialize(query, passages)
    @query = query
    @passages = passages
  end

  # The ids by descending score, ties kept in fused order; nil when the reranker failed.
  def order
    scores = scores_by_index
    @passages.keys.each_with_index
      .sort_by do |_, index| [
        -scores.fetch(index) do
          raise InvalidAnswer, "passage #{index} unscored"
        end,
        index
      ]
    end
      .map(&:first)
  rescue RubyLLM::Error,
    RubyLLM::ConfigurationError,
    Faraday::Error,
    JSON::ParserError,
    InvalidAnswer => error
    Rails.logger.warn("Memory search kept the fused order: #{error.class}: #{error.message}")
    nil
  end

  private
  def scores_by_index
    output = MemoryRerankerAgent.new(model: self.class.model,
      request_timeout: TIMEOUT
    ).ask(prompt).parsed
    scores = output["scores"] if output.is_a?(Hash)
    raise InvalidAnswer, "the answer has no scores" unless scores.is_a?(Array)

    scores.to_h do |score|
      index, value = score.values_at("index", "score") if score.is_a?(Hash)
      raise InvalidAnswer, "a score isn't an index and a number" unless index.is_a?(Integer) &&
        value.is_a?(Numeric)

      [ index, value ]
    end
  end

  def prompt
    passages = @passages.values.each_with_index.map do |text, index|
      "<passage index=\"#{index}\">#{ERB::Util.h(text.first(PASSAGE_LENGTH))}</passage>"
    end
    "<query>#{ERB::Util.h(@query)}</query>\n\n#{passages.join("\n\n")}"
  end
end
