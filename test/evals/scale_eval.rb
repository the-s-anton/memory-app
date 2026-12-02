# Scale eval: the hard eval's pages and questions inside a much larger corpus (distractor pages
# from test/evals/retrieval_scale/generate_haystack.py) spread over several accounts, in the
# development database so the slow load happens once. See test/evals/retrieval_scale/README.md.
#   EVAL_OPENAI_API_BASE=http://127.0.0.1:8765/v1 SCALE_DIR=/tmp/scale \
#     bin/rails runner test/evals/scale_eval.rb [load|score|all]
abort "Runs against the development database only" unless Rails.env.development?

if ENV["EVAL_OPENAI_API_BASE"].present?
  RubyLLM.config.openai_api_base = ENV["EVAL_OPENAI_API_BASE"]
  RubyLLM.config.openai_api_key = "stand-in"
end
ActiveJob::Base.queue_adapter = :test
ActiveRecord::Base.logger = nil

phase = ARGV.first || "all"
scale_dir = Pathname(ENV.fetch("SCALE_DIR", "/tmp/scale"))
hard_dir = Rails.root.join("test/evals/retrieval_hard")
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
percentile = ->(values, share) { values.sort[((values.size - 1) * share).round] }

account_for = lambda do |name|
  email = "scale-#{name}@example.com"
  user = User.find_by(email_address: email) || User.create!(email_address: email)
  user.personal_account
end

load_pages = lambda do |account, pages|
  membership = account.memberships.sole
  existing = account.memories.pluck(:title).to_set
  started, done = clock.(), 0
  pages.each do |page|
    next if existing.include?(page.fetch("title"))

    frontmatter = page.slice("title", "kind", "aliases").to_yaml
    memory = account.memories.create!(creator: membership,
      body: "#{frontmatter}---\n#{page.fetch("content")}"
    )
    Memories::EmbedJob.perform_now(memory)
    done += 1
    if (done % 500).zero?
      puts format("  %s: %d pages in %.0fs (%.1f pages/s)", account.name, done, clock.() - started,
        done / (clock.() - started)
      )
    end
  end
  puts format("  %s: loaded %d new pages in %.0fs", account.name, done, clock.() - started)
end

if phase.in?(%w[ load all ])
  main = account_for.("main")
  load_pages.(main, YAML.load_file(hard_dir.join("pages.yml")))
  load_pages.(main, YAML.load_file(scale_dir.join("main.yml")))
  scale_dir.glob("tenant*.yml").sort.each do |file|
    load_pages.(account_for.(file.basename(".yml").to_s), YAML.load_file(file))
  end
end

if phase.in?(%w[ score all ])
  account = account_for.("main")
  puts format("Corpus: %d pages / %d chunks in this account; %d pages / %d chunks in %d accounts",
    account.memories.count, Memory::Chunk.where(account_id: account.id).count,
    Memory.count, Memory::Chunk.count, Account.count
  )
  questions = YAML.load_file(hard_dir.join("questions.yml"))
  score = lambda do |question, slugs|
    ranks = question.fetch("answers").map { |answer| slugs.index(answer)&.succ }
    # More answers than the cutoff (5) count as found when they fill the top ranks.
    if question["all"]
      (ranks.max - [ ranks.size - 5, 0 ].max unless ranks.include?(nil))
    else
      ranks.compact.min
    end
  end
  rows = questions.map do |question|
    text = question.fetch("question")
    t = clock.()
    fused = account.memories.search(text, rerank: false).results.map { it.memory.slug }
    fused_seconds = clock.() - t
    t = clock.()
    search = account.memories.search(text)
    slugs = search.results.map { it.memory.slug }
    question.merge("rank" => score.(question, slugs), "fused_rank" => score.(question, fused),
      "top" => slugs.first(5), "seconds" => clock.() - t, "fused_seconds" => fused_seconds
    )
  end

  recall = ->(group, key) { group.count { |row| row[key]&.<=(5) }.fdiv(group.size) }
  mrr = ->(group, key) { group.sum { |row| row[key] ? 1.0 / row[key] : 0 }.fdiv(group.size) }
  puts "  kind          n    reranked R@5 / MRR   fused only R@5 / MRR"
  rows.group_by { it["kind"] }.sort.push([ "all", rows ]).each do |kind, group|
    puts format("  %-12s %-4d %.2f / %.2f          %.2f / %.2f", kind, group.size,
      recall.(group, "rank"), mrr.(group, "rank"),
      recall.(group, "fused_rank"), mrr.(group, "fused_rank")
    )
  end
  %w[ fused_seconds seconds ].each do |key|
    values = rows.map { it[key] }
    puts format("  %-14s p50 %.3fs p95 %.3fs max %.3fs", key, percentile.(values, 0.5),
      percentile.(values, 0.95), values.max
    )
  end
  rows.reject { it["rank"]&.<=(5) }.each do |row|
    ranks = "rank #{row["rank"] || "-"}, fused #{row["fused_rank"] || "-"}"
    puts "  miss [#{row["kind"]}] (#{ranks}): #{row["question"]} -> #{row["top"].join(", ")}"
  end

  threads = Integer(ENV.fetch("SCALE_CLIENTS", 8))
  if ActiveRecord::Base.connection_pool.size < threads
    abort "Run with RAILS_MAX_THREADS=#{threads} or more so every client gets a connection"
  end
  queue = Queue.new
  questions.each { queue << it.fetch("question") }
  latencies = Concurrent::Array.new
  started = clock.()
  Array.new(threads) do
    Thread.new do
      ActiveRecord::Base.connection_pool.with_connection do
        while (text = queue.pop(true) rescue nil)
          t = clock.()
          account.memories.search(text, rerank: false).results
          latencies << clock.() - t
        end
      end
    end
  end.each(&:join)
  puts format("  %d concurrent clients, fused search: %.1f searches/s, p50 %.3fs p95 %.3fs",
    threads, latencies.size / (clock.() - started),
    percentile.(latencies, 0.5), percentile.(latencies, 0.95)
  )
end
