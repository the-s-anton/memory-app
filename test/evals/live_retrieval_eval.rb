# Live retrieval eval on a deployed app: the same pages, questions and scoring as
# test/evals/retrieval_eval.rb, but with the production providers, pgvector and reranker.
# Loads the set into a throwaway user's personal account, scores every question with and
# without the reranker, times each stage, then deletes the account.
#   fly console -a <app> --vm-memory 1024 -C "bin/rails runner test/evals/live_retrieval_eval.rb"
#   EVAL_SET=retrieval bin/rails runner test/evals/live_retrieval_eval.rb   # the original 50
directory = Rails.root.join("test/evals", ENV.fetch("EVAL_SET", "retrieval_hard"))
cutoff = 5
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
user = User.create!(email_address: "retrieval-eval-#{SecureRandom.hex(4)}@example.com")
account = user.personal_account
membership = account.memberships.sole

begin
  pages = directory.glob("*.yml").reject { |file| file.basename.to_s == "questions.yml" }
    .flat_map { |file| YAML.load_file(file) }
  started = clock.()
  pages.each do |page|
    frontmatter = page.slice("title", "kind", "aliases").to_yaml
    memory = account.memories.create!(creator: membership,
      body: "#{frontmatter}---\n#{page.fetch("content")}"
    )
    Memories::EmbedJob.perform_now(memory)
  end
  chunks = Memory::Chunk.where(account_id: account.id)
  puts format("Loaded and embedded %d pages (%d chunks, ~%d embedding tokens) in %.0fs",
    pages.size, chunks.count, chunks.sum("length(content)") / 4, clock.() - started
  )

  questions = YAML.load_file(directory.join("questions.yml"))
  score = lambda do |question, slugs|
    ranks = question.fetch("answers").map { |answer| slugs.index(answer)&.succ }
    question["all"] ? (ranks.max unless ranks.include?(nil)) : ranks.compact.min
  end
  rows = questions.map do |question|
    text = question.fetch("question")
    t = clock.()
    Memory.embedding_for(text, timeout: Memory::QUERY_EMBEDDING_TIMEOUT)
    embed_seconds = clock.() - t

    t = clock.()
    fused = account.memories.search(text, rerank: false)
    fused_slugs = fused.results.map { |result| result.memory.slug }
    fused_seconds = clock.() - t

    t = clock.()
    search = account.memories.search(text)
    slugs = search.results.map { |result| result.memory.slug }
    seconds = clock.() - t

    question.merge("rank" => score.(question, slugs), "fused_rank" => score.(question, fused_slugs),
      "top" => slugs.first(cutoff), "seconds" => seconds, "fused_seconds" => fused_seconds,
      "embed_seconds" => embed_seconds, "reranked" => search.reranked?
    )
  end

  recall = ->(group, key) { group.count { |row| row[key]&.<=(cutoff) }.fdiv(group.size) }
  mrr = ->(group, key) { group.sum { |row| row[key] ? 1.0 / row[key] : 0 }.fdiv(group.size) }
  percentile = ->(values, share) { values.sort[((values.size - 1) * share).round] }
  puts "Retrieval eval (live, #{directory.basename}): #{rows.size} questions, embedding model " \
    "#{account.memories.where.not(embedding_model: nil).pick(:embedding_model).inspect}, " \
    "rerank model #{Rails.configuration.x.memory_rerank_model.inspect}"
  puts "  kind          n    reranked R@5 / MRR   fused only R@5 / MRR"
  rows.group_by { |row| row["kind"] }.sort.push([ "all", rows ]).each do |kind, group|
    puts format("  %-12s %-4d %.2f / %.2f          %.2f / %.2f", kind, group.size,
      recall.(group, "rank"), mrr.(group, "rank"),
      recall.(group, "fused_rank"), mrr.(group, "fused_rank")
    )
  end
  %w[ embed_seconds fused_seconds seconds ].each do |key|
    values = rows.map { |row| row[key] }
    puts format("  %-14s p50 %.2fs p95 %.2fs max %.2fs", key, percentile.(values, 0.5),
      percentile.(values, 0.95), values.max
    )
  end
  puts "  reranker answered #{rows.count { |row| row["reranked"] }} of #{rows.size} searches"
  rows.reject { |row| row["rank"]&.<=(cutoff) }.each do |row|
    ranks = "rank #{row["rank"] || "-"}, fused #{row["fused_rank"] || "-"}"
    puts "  miss [#{row["kind"]}] (#{ranks}): #{row["question"]} -> #{row["top"].join(", ")}"
  end
ensure
  account.destroy!
  user.destroy!
  puts "Cleaned up the eval account."
end
