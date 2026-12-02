# Reorders search candidates by a model's relevance score for each candidate's best passage:
# a second, slower look at the top candidates that hybrid fusion found, as GBrain does with a
# cross-encoder (src/core/search/rerank.ts). It fails open: on a provider error or an answer
# that doesn't score every passage, the fused order stands.
class Memory::Search::Reranker
  InvalidAnswer = Class.new(StandardError)

  # Search runs in web requests and the write budget; a slow reranker is skipped, not waited for.
  TIMEOUT = 5
  PASSAGE_LENGTH = 1_200
  # The same query over the same passages scores the same; a repeated search skips the model.
  CACHE_FOR = 1.day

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
    @passages.keys.zip(scores, 0..).sort_by { |_, score, index| [ -score, index ] }.map(&:first)
  rescue RubyLLM::Error,
    RubyLLM::ConfigurationError,
    Faraday::Error,
    JSON::ParserError,
    InvalidAnswer => error
    Rails.logger.warn("Search kept the fused order: #{error.class}: #{error.message}")
    nil
  end

  private
  # One score per passage, in passage order; only a valid answer is cached.
  def scores
    key = [ "memory-rerank", self.class.model, Digest::SHA256.hexdigest(prompt) ]
    Rails.cache.fetch(key, expires_in: CACHE_FOR) { model_scores }
  end

  def model_scores
    output = MemoryRerankerAgent.new(model: self.class.model,
      request_timeout: TIMEOUT
    ).ask(prompt).parsed
    values = output["scores"] if output.is_a?(Hash)
    unless values.is_a?(Array) && values.size == @passages.size && values.all?(Numeric)
      raise InvalidAnswer, "the answer doesn't score every passage"
    end

    values
  end

  def prompt
    @prompt ||= begin
      passages = @passages.values.each_with_index.map do |text, index|
        "<passage index=\"#{index}\">#{ERB::Util.h(text.first(PASSAGE_LENGTH))}</passage>"
      end
      "<query>#{ERB::Util.h(@query)}</query>\n\n#{passages.join("\n\n")}"
    end
  end
end
