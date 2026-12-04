require "test_helper"

class Memory::SearchableTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_personal)
    @account = @membership.account
  end

  test "an invoice number is found by keyword alone, with a highlighted snippet and its links" do
    content = "Invoice INV-2026-0042 was paid on time.\n\n- part_of [[acme]]"
    invoice = create_memory("Acme invoice", content, embedding: synthetic_vector(0))
    stub_embeddings("INV-2026-0042" => synthetic_vector(9))

    search = @account.memories.search("INV-2026-0042")

    assert_not search.keyword_only?
    assert_equal [ invoice, memories(:acme) ], search.results.map(&:memory)
    result = search.results.first
    assert_equal "keyword", result.match
    start, stop = Memory::HIGHLIGHT_START, Memory::HIGHLIGHT_STOP
    assert_match(/\A#{start}Invoice#{stop} #{start}INV-2026-0042#{stop} was paid on time\./,
      result.snippet
    )
    assert_equal [ [ "part_of", memories(:acme), :outgoing ] ],
      result.neighbours.map { |neighbour|
        [ neighbour.relation, neighbour.memory, neighbour.direction ]
      }
  end

  test "semantic search reads only the searching account's chunks" do
    mine = create_memory("Telescope budget", "Lenses cost more this year.",
      embedding: synthetic_vector(0, 1)
    )
    grace = memberships(:grace_personal)
    theirs = grace.account.memories.create!(creator: grace,
      body: "---\ntitle: Orbit notes\nkind: note\n---\nPlanets move.\n"
    )
    embed_synthetically(theirs, synthetic_vector(0))
    stub_embeddings("where do the planets go" => synthetic_vector(0))

    results = @account.memories.search("where do the planets go").results

    assert_includes results.map(&:memory), mine
    assert_not_includes results.map(&:memory), theirs
  end

  test "one semantic search spans the accounts searched and no others" do
    mine = create_memory("Telescope budget", "Lenses cost more this year.",
      embedding: synthetic_vector(0, 1)
    )
    work = memberships(:ada_analytical_engine)
    ours = work.account.memories.create!(creator: work,
      body: "---\ntitle: Orbit notes\nkind: note\n---\nPlanets move.\n"
    )
    embed_synthetically(ours, synthetic_vector(0))
    grace = memberships(:grace_personal)
    theirs = grace.account.memories.create!(creator: grace,
      body: "---\ntitle: Star notes\nkind: note\n---\nStars shine.\n"
    )
    embed_synthetically(theirs, synthetic_vector(0))
    stub_embeddings("where do the planets go" => synthetic_vector(0))

    search = Memory.where(account: [ @account, work.account ]).search("where do the planets go")

    assert_not search.keyword_only?
    assert_equal [ ours, mine ], search.results.map(&:memory)
  end

  test "keyword search finds a page by the words it holds after an edit, not before" do
    page = create_memory("Café supplier", "We buy beans from Lisbon.")
    stub_embedding_outage

    page.update!(body: "---\ntitle: Café supplier\nkind: note\naliases: [\"roaster\"]\n---\n" \
      "We buy beans from Porto.\n"
                )

    assert_equal [ page ], @account.memories.search("porto").results.map(&:memory)
    assert_equal [ page ], @account.memories.search("roaster").results.map(&:memory)
    assert_equal [ page ], @account.memories.search("cafe").results.map(&:memory)
    assert_empty @account.memories.search("lisbon").results
  end

  test "a misspelled or unaccented name still finds the page by keyword" do
    jose = create_memory("José Müller", "Runs the Zurich office.")
    stub_embeddings("Jose Mueller" => synthetic_vector(9), "jose" => synthetic_vector(9))

    assert_equal [ jose ], @account.memories.search("Jose Mueller").results.map(&:memory)
    assert_equal [ jose ], @account.memories.search("jose").results.map(&:memory)
  end

  test "a name typed with swapped letters in a question finds the page among similar names" do
    aaron = create_memory("Aaron Castillo", "Works from Lisbon.")
    create_memory("Aaron Russo", "Works from Berlin.")
    create_memory("Carla Castillo", "Works from Madrid.")
    create_memory("Marta Park", "Works from Seoul.")
    stub_embedding_outage

    results = @account.memories.search("what's Aaorn Catsillo's time zone").results

    assert_equal aaron, results.first.memory
    assert_equal "Marta Park",
      @account.memories.search("what's Matra Park's time zone").results.first.memory.title
  end

  test "an ordinary word no page holds is not taken for a misspelled name" do
    create_memory("Noor Ghosh", "Works at Lumen.")
    lumen = create_memory("Lumen Mobility", "A fleet customer in Cincinnati.")
    stub_embedding_outage

    results = @account.memories.search("Our contact at the fleet customer in Cincinnati, " \
      "whose contract renews soon?"
                                      ).results

    assert_equal [ lumen ], results.map(&:memory)
  end

  test "the reranker judges the question with its misspelled name corrected" do
    create_memory("Aaron Castillo", "Works from Lisbon.")
    create_memory("Carla Castillo", "Works from Madrid.")
    stub_embedding_outage
    stub_rerank { |passages| passages.map { 5 } }

    with_reranking { @account.memories.search("what's Aaorn Catsillo's time zone").results }

    assert_requested(:post, RERANK_URL) do |sent|
      sent.body.include?("<query>what&#39;s aaron castillo&#39;s time zone</query>")
    end
  end

  test "the reranker reads the question's dates also as timelines write them" do
    create_memory("Heron project", "## Timeline\n\n- **2026-05-14** | Passed the security review")
    create_memory("Ibis project", "## Timeline\n\n- **2026-07-21** | Passed the security review")
    stub_embedding_outage
    stub_rerank { |passages| passages.map { 5 } }

    with_reranking do
      @account.memories.search("who passed the security review in May 2026").results
    end

    assert_requested(:post, RERANK_URL) do |sent|
      sent.body.include?("<query>who passed the security review in May 2026 (2026-05)</query>")
    end
  end

  test "a paraphrase is found by meaning alone, with the page opening as its snippet" do
    jane = create_memory("Jane Doe", "Jane decides what the platform team spends on servers.",
      embedding: synthetic_vector(1)
    )
    create_memory("Lunch spots", "Tacos on Fridays.", embedding: synthetic_vector(2))
    stub_embeddings("who owns infra budget" => synthetic_vector(1))

    results = @account.memories.search("who owns infra budget").results

    assert_equal [ jane ], results.map(&:memory)
    assert_equal "semantic", results.first.match
    assert_equal "Jane decides what the platform team spends on servers.", results.first.snippet
  end

  test "a page found both ways outranks one found only by meaning" do
    both = create_memory("Telescope budget", "Spending on the new telescope.",
      embedding: synthetic_vector(1, 2)
    )
    meaning_only = create_memory("Observatory", "Where we look at stars.",
      embedding: synthetic_vector(1)
    )
    stub_embeddings("telescope" => synthetic_vector(1))

    results = @account.memories.search("telescope").results

    assert_equal [ both, meaning_only ], results.map(&:memory)
    assert_equal %w[ both semantic ], results.map(&:match)
  end

  test "an exact alias or slug match comes first" do
    other = create_memory("JD notes", "JD said JD wants JD everywhere.",
      embedding: synthetic_vector(3)
    )
    jane = create_memory("Jane Doe", "Runs infrastructure.", aliases: [ "JD" ],
      embedding: synthetic_vector(4)
    )
    stub_embeddings("jd" => synthetic_vector(3), "jane-doe" => synthetic_vector(3))

    assert_equal [ jane, other ], @account.memories.search("jd").results.map(&:memory)
    assert_equal "exact", @account.memories.search("jd").results.first.match
    assert_equal jane, @account.memories.search("jane-doe").results.first.memory
  end

  test "a question finds the page holding its rarest words when no page holds them all" do
    secrets = create_memory("Security review", "Production secrets rotate every 90 days.")
    3.times do |number|
      create_memory("Ops note #{number}", "Production often runs hot. Production often pages us.")
    end
    stub_embedding_outage

    results = @account.memories.search("How often are production secrets rotated?").results

    assert_equal secrets, results.first.memory
    assert_equal "keyword", results.first.match
  end

  test "a question naming a month finds the page whose timeline holds that event in it" do
    create_memory("Ibis project", "Its security review passed late.\n\n## Timeline\n\n" \
      "- **2026-05-03** | Shipped the beta [Source: Ada]\n" \
      "- **2026-08-10** | Passed the security review [Source: Ada]"
    )
    may = create_memory("Heron project", "## Timeline\n\n" \
      "- **2026-05-14** | Passed the security review [Source: Ada]\n" \
      "- **2026-08-02** | Shipped the beta [Source: Ada]"
    )
    create_memory("Crane project", "## Timeline\n\n- **2025-02-01** | Passed the security review")
    stub_embedding_outage

    results = @account.memories.search("Which project passed its security review in May 2026?")
      .results

    assert_equal may, results.first.memory
  end

  test "dates written out in prose match the same day or month asked for in any form" do
    create_memory("Osprey deal", "The contract was signed on July 14, 2026 in Porto, " \
      "and 05 copies may follow."
    )
    signed = create_memory("Kestrel deal", "The contract was signed on 14 May 2026 in Lisbon.")
    stub_embedding_outage

    assert_equal signed, @account.memories.search("contract signed 2026-05-14").results.first.memory
    assert_equal signed, @account.memories.search("which contract was signed on May 14?").results
      .first.memory
  end

  test "a long question keeps its rarest words, however many common ones it holds" do
    zurich = create_memory("Slate", "Their office is in Zurich.")
    3.times do |number|
      create_memory("Customer #{number}", "Our main contact at the large retail analytics " \
        "customer whose annual contract renews in January is into running outside work."
      )
    end
    stub_embedding_outage

    results = @account.memories.search("Thinking about our main contact at the large retail " \
      "analytics customer whose annual contract renews in January, in Zurich: what are they " \
      "into outside work?"
                                      ).results

    assert_includes results.map(&:memory), zurich
  end

  test "a query of hundreds of words counts only a bounded set of them" do
    stub_embedding_outage
    words = Array.new(160) { |index| "w#{index.to_s(36)}" }
    filters = 0
    count_filters = ->(*, payload) { filters = [ filters, payload[:sql].scan("FILTER").size ].max }

    ActiveSupport::Notifications.subscribed(count_filters, "sql.active_record") do
      @account.memories.search(words.join(" ")).results
    end

    assert_operator filters, :<=, Memory::RARE_TERM_CANDIDATE_LIMIT
  end

  test "a page linked from a top match joins the results, for questions that span two pages" do
    dana = @account.memories.create!(creator: @membership,
      body: "---\ntitle: Dana Whitfield\nkind: person\n---\nDana Whitfield sails on weekends.\n"
    )
    embed_synthetically(dana, synthetic_vector(9))
    create_memory("Orbit Freight",
      "A freight customer in Leeds renewing in May. Our contact is Dana Whitfield.",
      embedding: synthetic_vector(0)
    )
    question = "who is our contact at the freight customer in Leeds"
    stub_embeddings(question => synthetic_vector(0))

    results = @account.memories.search(question).results

    assert_includes results.map(&:memory), dana
  end

  test "a question asking for a list keeps its slots for the pages it lists, not linked ones" do
    dana = @account.memories.create!(creator: @membership,
      body: "---\ntitle: Dana Whitfield\nkind: person\n---\nDana Whitfield sails on weekends.\n"
    )
    leeds = 5.times.map do |number|
      create_memory("Freight #{number}", "A freight customer based in Leeds. Our contact is " \
        "#{number.zero? ? "[[dana-whitfield]]" : "someone"}."
      )
    end
    stub_embedding_outage

    results = @account.memories.search("Which of our customers are based in Leeds?").results

    assert_equal leeds.to_set, results.first(5).map(&:memory).to_set
    assert_not_includes results.first(5).map(&:memory), dana
  end

  test "a page is found by its closest chunk, which becomes the snippet" do
    handbook = create_memory("Engineering handbook", "On-call, deploys and reviews.")
    chunk(handbook, 0, "On-call rotates every Monday.", synthetic_vector(2))
    chunk(handbook, 1, "No deploys after 14:00 on Fridays.", synthetic_vector(1))
    chunk(handbook, 2, "Billing changes need two approvals.", synthetic_vector(3))
    lunch = create_memory("Lunch spots", "Tacos on Fridays.", embedding: synthetic_vector(1, 4))
    stub_embeddings("can i ship late in the week" => synthetic_vector(1))

    results = @account.memories.search("can i ship late in the week").results

    assert_equal [ handbook, lunch ], results.map(&:memory)
    assert_equal "No deploys after 14:00 on Fridays.", results.first.snippet
  end

  test "the reranker reorders candidates by its scores, after an exact match" do
    exact = create_memory("Deploys", "How we deploy.")
    first = create_memory("Deploy log", "Deploys deploys deploys on Monday.")
    second = create_memory("Deploy freeze", "Deploys stop in late December.")
    stub_embedding_outage
    stub_rerank do |passages|
      passages.map { |_, text| text.include?("December") ? 9 : 2 }
    end

    search = with_reranking { @account.memories.search("deploys").tap(&:results) }

    assert_equal [ exact, second, first ], search.results.map(&:memory)
    assert search.reranked?
    assert_requested(:post, RERANK_URL) do |sent|
      body = JSON.parse(sent.body)
      body["model"] == "gpt-6-luna" && body.dig("reasoning", "effort") == "none" &&
        sent.body.include?("<query>deploys</query>") && sent.body.include?("Deploy freeze")
    end
  end

  test "the reranker reads the passage holding the query's rare words, not just the closest one" do
    handbook = create_memory("Engineering handbook", "On-call, deploys and reviews.")
    chunk(handbook, 0, "Deploys need a green build and a reviewer.", synthetic_vector(1))
    chunk(handbook, 1, "Hotfix deploys skip the Thursday freeze.", synthetic_vector(2))
    other = create_memory("Release notes", "Deploys went out on Monday.",
      embedding: synthetic_vector(1, 3)
    )
    stub_embeddings("do hotfix deploys skip the freeze" => synthetic_vector(1))
    sent = []
    stub_rerank do |passages|
      sent = passages.map(&:last)
      passages.map { 5 }
    end

    with_reranking { @account.memories.search("do hotfix deploys skip the freeze").results }

    assert sent.any? { it.include?("Hotfix deploys skip the Thursday freeze") }, sent.inspect
    assert_includes @account.memories.search("do hotfix deploys skip the freeze").results
      .map(&:memory), other
  end

  test "a repeated search reuses its query embedding and reranker order" do
    create_memory("Deploy log", "Deploys deploys deploys on Monday.",
      embedding: synthetic_vector(1)
    )
    create_memory("Deploy freeze", "Deploys stop in late December.", embedding: synthetic_vector(2))
    stub_embeddings("deploy schedule" => synthetic_vector(1, 2))
    stub_rerank { |passages| passages.map { |_, text| text.include?("December") ? 9 : 2 } }

    orders = with_cache do
      with_reranking do 2.times.map do
        unit_of_work { @account.memories.search("deploy schedule").results.map(&:memory) }
      end
      end
    end

    assert_equal orders.first, orders.second
    assert_requested(:post, EmbeddingTestHelper::EMBEDDINGS_URL, times: 1)
    assert_requested(:post, RERANK_URL, times: 1)
  end

  test "the query embedding cache is per account, so one account's searches can't be timed by another" do
    stub_embeddings("deploy schedule" => synthetic_vector(1))

    with_cache do
      accounts(:ada_personal).memories.search("deploy schedule").results
      accounts(:analytical_engine).memories.search("deploy schedule").results
    end

    assert_requested(:post, EmbeddingTestHelper::EMBEDDINGS_URL, times: 2)
  end

  test "a search that asks for no reranking makes no model call" do
    create_memory("Deploy log", "Deploys deploys deploys on Monday.")
    create_memory("Deploy freeze", "Deploys stop in late December.")
    stub_embedding_outage

    search = with_reranking { @account.memories.search("deploys", rerank: false).tap(&:results) }

    assert_equal 2, search.results.size
    assert_not search.reranked?
    assert_not_requested(:post, RERANK_URL)
  end

  test "the fused order stands when the reranker fails" do
    create_memory("Deploy log", "Deploys deploys deploys on Monday.")
    create_memory("Deploy freeze", "Deploys stop in late December.")
    stub_embedding_outage
    fused = @account.memories.search("deploys").results.map(&:memory)
    stub_request(:post, RERANK_URL).to_return(status: 503,
      body: { error: { message: "Down" } }.to_json
    )

    search = with_reranking { @account.memories.search("deploys").tap(&:results) }

    assert_equal fused, search.results.map(&:memory)
    assert_not search.reranked?
  end

  test "keyword results still come back when the embedding provider fails" do
    stub_embedding_outage

    search = @account.memories.search("analytical engines")

    assert search.keyword_only?
    assert_equal [ memories(:acme) ], search.results.map(&:memory)
    assert_equal "keyword", search.results.first.match
  end

  test "pages from another account and archived pages never appear" do
    embed_synthetically(memories(:grace_note), synthetic_vector(5))
    create_memory("Old compiler", "Compiler history.", embedding: synthetic_vector(5)).archived!
    stub_embeddings("compiler" => synthetic_vector(5))

    assert_empty @account.memories.search("compiler").results
  end

  test "the ranking runs past the results, which are its first entries" do
    pages = (1..15).map do |number|
      create_memory("Orbit note #{number}", "Orbit launch #{number}.")
    end
    stub_embedding_outage

    search = @account.memories.search("orbit launch")

    assert_equal pages.map(&:id).sort, search.ranking.map(&:first).sort
    assert_equal search.ranking.first(Memory::RESULT_LIMIT).map(&:first),
      search.results.map { it.memory.id }
  end

  test "the index lists active pages newest first as slug, kind, title and summary, capped" do
    now = Time.current
    rows = (1..Memory::INDEX_LIMIT).map do |number|
      {
        account_id: @account.id,
        creator_id: @membership.id,
        slug: "page-#{number}",
        title: "Page #{number}",
        kind: "note",
        summary: "Summary #{number}.",
        body: "Page #{number}",
        content_digest: "digest-#{number}",
        search_document: "'page':1A,2C",
        created_at: now,
        updated_at: now - number.minutes
      }
    end
    Memory.insert_all!(rows)
    memories(:acme).update_columns(updated_at: now)
    create_memory("Archived", "Gone.").tap do |memory|
      memory.update_columns(status: "archived", updated_at: now + 1.minute)
    end

    lines = Memory.index_for(@account).lines(chomp: true)

    assert_equal Memory::INDEX_LIMIT, lines.size
    assert_equal "acme · company · Acme · Acme builds analytical engines.", lines.first
    assert_equal "page-1 · note · Page 1 · Summary 1.", lines.second
    assert_not_includes lines.join, "page-#{Memory::INDEX_LIMIT}"
    assert_not_includes lines.join, "compiler-notes"
  end

  private
  RERANK_URL = "https://api.openai.com/v1/responses"

  def chunk(memory, position, content, vector)
    memory.chunks.create!(position:, content:, digest: "synthetic-#{position}", embedding: vector,
      embedding_model: "text-embedding-3-small"
    )
  end

  def with_cache
    previous = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rails.cache = previous
  end

  def with_reranking
    previous = Rails.configuration.x.memory_rerank_model
    Rails.configuration.x.memory_rerank_model = "gpt-6-luna"
    yield
  ensure
    Rails.configuration.x.memory_rerank_model = previous
  end

  # Answers the reranker with one score per [index, text] passage it was sent, in passage order.
  def stub_rerank(&scores_for)
    with_synthetic_api_key
    stub_request(:post, RERANK_URL).to_return do |request|
      prompt = JSON.parse(request.body).to_s
      passages = prompt.scan(/<passage index=\\?"(\d+)\\?">(.*?)<\/passage>/m)
        .map { |index, text| [ index.to_i, text ] }
      answer = { scores: scores_for.call(passages) }.to_json
      {
        headers: { "Content-Type" => "application/json" },
        body: {
          id: "resp_test",
          model: "gpt-6-luna",
          status: "completed",
          output: [
            {
              type: "message",
              id: "msg_test",
              role: "assistant",
              content: [ { type: "output_text", text: answer, annotations: [] } ]
            }
          ],
          usage: { input_tokens: 5, output_tokens: 1, total_tokens: 6 }
        }.to_json
      }
    end
  end

  def create_memory(title, content, aliases: [], embedding: nil)
    body = "---\ntitle: #{title}\nkind: note\naliases: #{aliases.to_json}\n---\n#{content}\n"
    unit_of_work do
      @account.memories.create!(creator: @membership, body: body).tap do |memory|
        embed_synthetically(memory, embedding) if embedding
      end
    end
  end
end
