# Live upkeep eval: loads a messy account (test/evals/upkeep/corpus.yml) straight into a
# throwaway user's personal account, embeds it, runs nightly maintenance twice and scores what
# it merged, linked and kept apart. Then checks the write pipeline's newer-fact-wins rule with
# assistant saves that arrive out of order. Deletes the account at the end.
# Needs the production providers (embeddings, merger and writer models):
#   fly console -a <app> --vm-memory 1024 -C "bin/rails runner test/evals/upkeep_eval.rb"
# UPKEEP_CORPUS points at another corpus file, e.g. one copied onto a release without it.
set = YAML.load_file(ENV.fetch("UPKEEP_CORPUS") { Rails.root.join("test/evals/upkeep/corpus.yml") })
corpus, saves = set.values_at("pages", "out_of_order_saves")
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
# Accounts left by an earlier run that stopped before its cleanup.
User.where("email_address LIKE 'upkeep-eval-%@example.com'").find_each do |leftover|
  leftover.personal_account.destroy!
  leftover.destroy!
end
user = User.create!(email_address: "upkeep-eval-#{SecureRandom.hex(4)}@example.com")
account = user.personal_account
membership = account.memberships.sole
summary_of = ->(memory) { memory.body.split(/^---\s*$/, 3).last.strip.split(/\n\s*\n/).first.to_s }

begin
  pages = corpus.to_h do |page|
    frontmatter = page.slice("title", "kind", "aliases").to_yaml
    memory = account.memories.create!(creator: membership,
      body: "#{frontmatter}---\n#{page.fetch("content")}"
    )
    at = page.fetch("created").days.ago
    memory.update_columns(created_at: at, updated_at: at)
    [ page.fetch("key"), memory ]
  end
  pages.each_value { |memory| Memories::EmbedJob.perform_now(memory) }

  runs = 2.times.map do
    started = clock.()
    Memory::Maintenance.new(account).run
    { seconds: clock.() - started, changes: account.memory_changes.maintenance.count }
  end

  pages.each_value(&:reload)
  holder = ->(memory) { memory.merged_into ? holder.(memory.merged_into.reload) : memory }
  together = ->(a, b) { holder.(pages[a]) == holder.(pages[b]) }
  linked = lambda do |a, b|
    ids = [ holder.(pages[a]).id, holder.(pages[b]).id ]
    Memory::Link.related_to.where(source_id: ids, target_id: ids).exists?
  end
  pairs = ->(label) do
    keys = corpus.select { |page| page[label] }.group_by { |page| page[label] }
      .transform_values { |group| group.map { |page| page.fetch("key") } }
    keys.flat_map { |group, members| members.combination(2).map { |a, b| [ group, a, b ] } }
  end

  same = pairs.("group")
  found = same.select { |_, a, b| together.(a, b) }
  all_keys = corpus.map { |page| page.fetch("key") }
  merged_pairs = all_keys.combination(2).select { |a, b| together.(a, b) }
  same_set = same.map { |_, a, b| [ a, b ] }.to_set
  wrong = merged_pairs.reject { |pair| same_set.include?(pair) || same_set.include?(pair.reverse) }

  puts "Upkeep eval: #{pages.size} pages, #{same.size} same-subject pairs, " \
    "#{pairs.("trap").size} look-alike traps, #{pairs.("link").size} name-only pairs"
  runs.each_with_index do |run, index|
    puts format("Run %d: %.0fs, %d maintenance changes so far", index + 1, run[:seconds],
      run[:changes]
    )
  end
  puts format("Duplicate recall %d/%d (%.2f), precision %d/%d (%.2f)", found.size, same.size,
    found.size.fdiv(same.size), merged_pairs.size - wrong.size, merged_pairs.size,
    merged_pairs.empty? ? 1 : (merged_pairs.size - wrong.size).fdiv(merged_pairs.size)
  )
  (same - found).each { |group, a, b| puts "  missed #{group}: #{a} + #{b}" }
  wrong.each { |a, b| puts "  WRONG MERGE: #{a} + #{b}" }
  pairs.("link").each do |group, a, b|
    state = if together.(a, b) then "merged (against the identifier rule)"
    elsif linked.(a, b) then "linked"
    else "untouched"
    end
    puts "  name-only #{group}: #{a} + #{b} #{state}"
  end

  puts "Newer fact wins after merge (summary current; replaced Facts line struck through):"
  corpus.select { |page| page["checks"] }.each do |page|
    memory = holder.(pages.fetch(page.fetch("key")))
    summary = summary_of.(memory)
    current, stale, stale_fact = page.fetch("checks").values_at("current", "stale", "stale_fact")
    facts = Memory.list_items_under(memory.body, Memory::FACTS_HEADING)
    unmarked = stale_fact && facts.any? { |line| line.include?(stale_fact) && !line.include?("~~") }
    ok = summary.include?(current) && !summary.include?(stale)
    label = ok ? (unmarked ? "ok, stale fact unmarked" : "ok") : "FAIL"
    puts "  #{label} #{page["group"] || page["link"]} #{memory.slug}: #{summary}"
    puts "       facts: #{facts.map(&:strip).join(" / ")}" if !ok || unmarked
  end

  outcomes = account.memory_pair_decisions.group(:outcome).count
  puts "Decisions: #{outcomes.map { |outcome, count| "#{outcome} #{count}" }.join(", ")}"
  account.memory_changes.maintenance.rejected.each do |change|
    puts "  rejected maintenance change: #{change.decision_reason}"
  end

  # Out-of-order assistant saves through the write pipeline.
  puts "Write pipeline, out-of-order saves:"
  saves.each do |save|
    newer, older, current, stale = save.values_at("newer", "older", "current", "stale")
    first = account.memory_changes.submit(origin: :mcp, submitted_by: membership, markdown: newer)
    first.apply if first.reload.pending?
    second = account.memory_changes.submit(origin: :mcp, submitted_by: membership, markdown: older)
    second.apply if second.reload.pending?
    page = (second.reload.memory || first.reload.memory)&.reload
    summary = page ? summary_of.(page) : ""
    ok = summary.include?(current) && !summary.include?(stale)
    outcomes = [ first, second ].map { |change| "#{change.status}/#{change.kind}" }.join(" then ")
    puts "  #{ok ? "ok  " : "FAIL"} #{outcomes} #{page&.slug}: #{summary}"
    unless ok
      puts "       first: #{first.decision_reason}"
      puts "       second: #{second.decision_reason}"
    end
  end
ensure
  account.destroy!
  user.destroy!
  puts "Cleaned up the eval account."
end
