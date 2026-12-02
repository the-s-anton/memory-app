# Live write eval: scripted assistant saves (appends, a correction, an older report, an unclear
# subject, a new subject, an alias, a repeat, chatter) against a throwaway account with one long
# page, scoring where each save landed and what the writer model spent on it. Deletes the account.
# Needs the production writer model:
#   fly console -a <app> --vm-memory 1024 -C "bin/rails runner test/evals/write_eval.rb"
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
calls = []
MemoryWriterAgent.prepend(Module.new do
  define_method(:ask) do |*arguments, **options, &block|
    super(*arguments, **options, &block).tap do |response|
      tokens = response.tokens # ruby_llm 2.x: input excludes cache reads and writes
      # The prompt's own size too (characters / 4), as a check on the provider's input count.
      calls << {
        input: tokens.input.to_i + tokens.cache_read.to_i + tokens.cache_write.to_i,
        cached: tokens.cache_read.to_i,
        written: tokens.cache_write.to_i,
        output: tokens.output.to_i,
        prompt: arguments.first.to_s.length / 4
      }
    end
  end
end
                         )

User.where("email_address LIKE 'write-eval-%@example.com'").find_each do |leftover|
  leftover.personal_account.destroy!
  leftover.destroy!
end
user = User.create!(email_address: "write-eval-#{SecureRandom.hex(4)}@example.com")
account = user.personal_account
membership = account.memberships.sole
source = "[Source: ada via an assistant over MCP, 2026-10-01]"

begin
  timeline = (1..60).map do |number|
    date = (Date.new(2026, 10, 31) - number).iso8601
    "- **#{date}** | Weekly sync #{number}: reviewed the analytics roadmap with the team #{source}"
  end
  facts = [
    "[role] CTO at Acme",
    "[location] Based in Lisbon",
    "[team] Leads 40 engineers",
    "[focus] Owns the analytics platform",
    "[education] Studied mathematics in Porto",
    "[language] Speaks Portuguese, English and German",
    "[hiring] Hiring two staff engineers",
    "[budget] Owns the infrastructure budget",
    "[reports_to] Reports to the CEO, Sam Lee",
    "[interest] Rows on weekends",
    "[since] Joined Acme in 2021",
    "[board] Advises Initech"
  ].map { |fact| "- #{fact} #{source}" }
  pages = {
    jane: <<~MARKDOWN,
      ---
      title: Jane Doe
      kind: person
      aliases: [Jane D.]
      ---
      Jane Doe is CTO at Acme, where she leads 40 engineers and owns the analytics platform.

      ## Facts
      #{facts.join("\n")}

      ## Relations
      - works_at [[acme]]

      ## Timeline
      #{timeline.join("\n")}
    MARKDOWN
    acme: "---\ntitle: Acme\nkind: company\n---\nAcme builds analytical engines in Lisbon.\n\n" \
      "## Facts\n- [location] Headquartered in Lisbon #{source}\n",
    atlas: "---\ntitle: Project Atlas\nkind: project\naliases: [Atlas]\n---\nProject Atlas is " \
      "Acme's search rebuild.\n\n## Facts\n- [status] In development #{source}\n"
  }.transform_values { |body| account.memories.create!(creator: membership, body:) }
  pages.each_value { |memory| Memories::EmbedJob.perform_now(memory) }

  saves = [
    { text: "Jane Doe prefers written updates over meetings.", expect: :jane },
    {
      text: "Jane Doe left Acme and joined Globex as CTO in November 2026.",
      expect: :jane,
      check: ->(page) { page.summary.include?("Globex") }
    },
    {
      text: "Jane Doe is CTO at Acme.",
      expect: :jane,
      check: ->(page) { page.summary.include?("Globex") }
    },
    { text: "The launch moved to January 15.", expect: :reject },
    { text: "Priya Shah is head of sales at Initech.", expect: :create },
    {
      text: "Project Atlas: the team decided to use Postgres full-text search for v1.",
      source_url: "https://example.com/atlas/decisions",
      expect: :atlas
    },
    { text: "---\ntitle: Atlas\n---\nAtlas ships to beta on 2027-02-01.", expect: :atlas },
    # A repeat may be declined or applied, as long as the page doesn't change.
    { text: "Jane Doe prefers written updates over meetings.", expect: :unchanged, page: :jane },
    {
      text: "Acme moved its headquarters from Lisbon to Austin in 2026.",
      expect: :acme,
      check: ->(page) { page.body.include?("Austin") }
    },
    { text: "Thanks, that was really helpful!", expect: :reject }
  ]

  rows = saves.map do |save|
    target = pages[save[:page] || save[:expect]]&.reload
    body_before = target&.body
    page_chars = body_before&.length
    before = calls.size
    started = clock.()
    change = account.memory_changes.submit(origin: :mcp, submitted_by: membership,
      markdown: save[:text], source_url: save[:source_url]
    )
    3.times { change.reload.pending? ? change.apply : break }
    seconds = clock.() - started
    landed = case save[:expect]
    when :reject then change.rejected?
    when :create then change.applied? && change.kind == "create"
    when :unchanged then target.reload.body == body_before && !change.pending?
    else
      change.applied? && change.memory == pages[save[:expect]] &&
        (save[:check].nil? || save[:check].(change.memory.reload))
    end
    tokens = calls[before..].to_a
    {
      text: save[:text].lines.last.strip,
      ok: landed,
      status: change.status,
      kind: change.kind,
      slug: change.memory&.slug,
      reason: change.decision_reason,
      seconds:,
      page_chars:,
      input: tokens.sum { it[:input] },
      prompt: tokens.sum { it[:prompt] },
      cached: tokens.sum { it[:cached] },
      written: tokens.sum { it[:written] },
      output: tokens.sum { it[:output] }
    }
  end

  timeline_kept = (timeline - pages[:jane].reload.timeline_lines).empty?
  expected_pages = pages.size + 1
  median = ->(values) { values.sort[values.size / 2] }
  updates = rows.select { |row| row[:page_chars] && %w[ append edit ].include?(row[:kind]) }

  puts "Write eval: #{rows.size} saves, Jane's page #{pages[:jane].body.length} characters"
  rows.each do |row|
    puts format("%s %-62s %-8s %-6s %-14s in %5d (cached %5d, written %5d) prompt ~%5d " \
      "out %4d %4.1fs  %s",
      row[:ok] ? "ok  " : "MISS", row[:text].truncate(62), row[:status], row[:kind].to_s,
      row[:slug].to_s, row[:input], row[:cached], row[:written], row[:prompt], row[:output],
      row[:seconds],
      row[:reason].to_s.truncate(90)
    )
  end
  puts "Landed right: #{rows.count { it[:ok] }}/#{rows.size}"
  puts "Pages: #{account.memories.active.count} (expected #{expected_pages}); " \
    "Jane's 60 earlier timeline lines kept: #{timeline_kept}"
  if updates.any?
    puts format("Appends and edits: median writer output %d tokens against a target page of " \
      "about %d tokens (characters / 4) that a whole-page answer would repeat; median input %d",
      median.(updates.map { it[:output] }), median.(updates.map { it[:page_chars] / 4 }),
      median.(updates.map { it[:input] })
    )
  end
  puts format("Median save %.1fs, slowest %.1fs", median.(rows.map { it[:seconds] }),
    rows.map { it[:seconds] }.max
  )
ensure
  account.destroy!
  user.destroy!
end
