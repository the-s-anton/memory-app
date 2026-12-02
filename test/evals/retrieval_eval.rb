require "test_helper"

# Retrieval quality over a fixed corpus; not part of bin/ci. See test/evals/retrieval/README.md.
#   EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 bin/rails test test/evals/retrieval_eval.rb
#   OPENAI_API_KEY=... bin/rails test test/evals/retrieval_eval.rb   # live provider
class RetrievalEval < ActiveSupport::TestCase
  # EVAL_SET=retrieval_hard runs the harder set in test/evals/retrieval_hard instead.
  DIRECTORY = Rails.root.join("test/evals", ENV.fetch("EVAL_SET", "retrieval"))
  CUTOFF = 5

  parallelize(workers: 1)

  setup do
    @api_base_before = RubyLLM.config.openai_api_base
    if ENV["EVAL_OPENAI_API_BASE"].present?
      RubyLLM.config.openai_api_base = ENV["EVAL_OPENAI_API_BASE"]
      RubyLLM.config.openai_api_key = "stand-in"
    else
      RubyLLM.config.openai_api_key = ENV.fetch("OPENAI_API_KEY")
      WebMock.allow_net_connect!
    end
    @membership = memberships(:ada_personal)
  end

  teardown do
    RubyLLM.config.openai_api_base = @api_base_before
    WebMock.disable_net_connect!(allow_localhost: true)
  end

  test "retrieval quality" do
    load_corpus
    rows = questions.map { |question| score(question) }

    report(rows)
    assert rows.any?
  end

  private
  def load_corpus
    DIRECTORY.glob("*.yml").reject do |file|
      file.basename.to_s == "questions.yml"
    end.flat_map do |file|
      YAML.load_file(file)
    end.each do |page|
      frontmatter = page.slice("title", "kind", "aliases").to_yaml
      memory = @membership.account.memories.create!(creator: @membership,
        body: "#{frontmatter}---\n#{page.fetch("content")}"
      )
      Memories::EmbedJob.perform_now(memory)
    end
  end

  def questions
    YAML.load_file(DIRECTORY.join("questions.yml")).each do |question|
      missing = question.fetch("answers") - @membership.account.memories.pluck(:slug)
      raise "Unknown answer pages #{missing} for #{question["question"]}" if missing.any?
    end
  end

  # A question marked all: true ranks at its last answer page, so it needs every one of them.
  def score(question)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    slugs = @membership.account.memories.search(question.fetch("question")).results
      .map { |result| result.memory.slug }
    seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    ranks = question.fetch("answers").map { |answer| slugs.index(answer)&.succ }
    # A question with more answers than the cutoff counts as found when they fill the top ranks.
    rank = if question["all"]
      (ranks.max - [ ranks.size - CUTOFF, 0 ].max unless ranks.include?(nil))
    else
      ranks.compact.min
    end
    question.merge("rank" => rank, "top" => slugs.first(CUTOFF), "seconds" => seconds)
  end

  def report(rows)
    puts "\nRetrieval eval: #{rows.size} questions, model #{embedding_model}"
    rows.group_by { |row| row["kind"] }.sort.push([ "all", rows ]).each do |kind, group|
      puts format("  %-10s n=%-3d R@#{CUTOFF} %.2f  MRR %.2f", kind, group.size,
        recall(group), mean_reciprocal_rank(group)
      )
    end
    seconds = rows.map { |row| row["seconds"] }.sort
    puts format("  search p50 %.2fs p95 %.2fs", seconds[seconds.size / 2],
      seconds[(seconds.size * 0.95).floor]
    )
    rows.reject { |row| row["rank"]&.<=(CUTOFF) }.each do |row|
      puts "  miss (rank #{row["rank"] || "-"}): #{row["question"]} -> #{row["top"].join(", ")}"
    end
  end

  def recall(rows)
    rows.count { |row| row["rank"]&.<=(CUTOFF) }.fdiv(rows.size)
  end

  def mean_reciprocal_rank(rows)
    rows.sum { |row| row["rank"] ? 1.0 / row["rank"] : 0 }.fdiv(rows.size)
  end

  def embedding_model
    @membership.account.memories.where.not(embedding_model: nil).pick(:embedding_model)
  end
end
