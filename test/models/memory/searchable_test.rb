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
    assert_equal [ invoice ], search.results.map(&:memory)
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

  test "a misspelled or unaccented name still finds the page by keyword" do
    jose = create_memory("José Müller", "Runs the Zurich office.")
    stub_embeddings("Jose Mueller" => synthetic_vector(9), "jose" => synthetic_vector(9))

    assert_equal [ jose ], @account.memories.search("Jose Mueller").results.map(&:memory)
    assert_equal [ jose ], @account.memories.search("jose").results.map(&:memory)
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

  test "keyword results still come back when the embedding provider fails" do
    stub_embedding_outage

    search = @account.memories.search("analytical engines")

    assert search.keyword_only?
    assert_equal [ memories(:acme) ], search.results.map(&:memory)
    assert_equal "keyword", search.results.first.match
  end

  test "pages from another account and archived pages never appear" do
    memories(:grace_note).update_columns(embedding: synthetic_vector(5))
    create_memory("Old compiler", "Compiler history.", embedding: synthetic_vector(5)).archived!
    stub_embeddings("compiler" => synthetic_vector(5))

    assert_empty @account.memories.search("compiler").results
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
  def create_memory(title, content, aliases: [], embedding: nil)
    body = "---\ntitle: #{title}\nkind: note\naliases: #{aliases.to_json}\n---\n#{content}\n"
    @account.memories.create!(creator: @membership, body: body).tap do |memory|
      memory.update_columns(embedding: embedding) if embedding
    end
  end
end
