require "test_helper"

class MemoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "the account page lists its memories, most recently updated first" do
    create_memory("Jane Doe", "Jane is CTO at Acme.")

    get account_memories_path(@account)

    assert_response :success
    assert_inertia_component "memories/index"
    assert_equal [ "Jane Doe", "Acme" ], titles
    assert_equal "Jane is CTO at Acme.", inertia.props[:memories].first[:summary]
  end

  test "the memory list pages through older pages" do
    MemoriesController::PAGE_SIZE.times { |index| create_memory("Note #{index}", "Text #{index}.") }

    get account_memories_path(@account)
    assert_equal MemoriesController::PAGE_SIZE, titles.size
    assert_equal account_memories_path(@account, page: 2), inertia.props[:pagination][:next_path]

    get account_memories_path(@account, page: 2)
    assert_equal [ "Acme" ], titles
  end

  test "the memory list filters by kind" do
    create_memory("Jane Doe", "Jane is CTO at Acme.")

    get account_memories_path(@account, kind: "company")

    assert_equal [ "Acme" ], titles
    assert_equal [ "Companies", 1 ], inertia.props[:kind_filters].find { |filter|
      filter[:current]
    }.values_at(:label, :count)

    get account_memories_path(@account, kind: "unknown")
    assert_equal 2, titles.size
  end

  test "a page lists the sources its changes came from" do
    @account.memory_changes.create!(origin: :mcp, memory: memories(:acme), kind: :edit,
      status: :applied, markdown: memories(:acme).body, decision_reason: "From the website",
      source_url: "https://example.com/acme"
    )

    get account_memory_path(@account, memories(:acme))

    assert_equal [
      {
        "url" => "https://example.com/acme",
        "host" => "example.com",
        "path" => "acme",
        "icon_path" => site_icon_path("example.com")
      }
    ], inertia.props[:memory][:sources]
  end

  test "a page still opens when an older change stored a source that isn't a valid URL" do
    change = @account.memory_changes.create!(origin: :mcp, memory: memories(:acme), kind: :edit,
      status: :applied, markdown: memories(:acme).body, decision_reason: "From the website",
      source_url: "https://example.com/acme"
    )
    change.update_column(:source_url, "https://exa^mple.com")

    get account_memory_path(@account, memories(:acme))

    assert_response :success
    assert_empty inertia.props[:memory][:sources]
  end

  test "a merged page says which page absorbed it" do
    duplicate = create_memory("Acme Inc", "Acme again.")
    duplicate.merge_into(memories(:acme), origin: :maintenance)

    get account_memory_path(@account, duplicate)

    assert_response :success
    assert inertia.props[:memory][:archived]
    assert_equal({ "title" => "Acme", "path" => account_memory_path(@account, memories(:acme)) },
      inertia.props[:memory][:merged_into]
    )
  end

  test "searching the account shows ranked results with how each matched, a snippet and links" do
    jane = create_memory("Jane Doe", "Jane is CTO at [[acme]].")
    embed_synthetically(jane, synthetic_vector(1))
    stub_embeddings("cto" => synthetic_vector(1))

    get account_memories_path(@account, q: "cto")

    assert_response :success
    assert_equal "cto", inertia.props[:search][:query]
    results = inertia.props[:search][:results]
    assert_equal [ "Jane Doe", "Acme" ], results.map { |each| each[:memory][:title] }
    result = results.first
    assert_equal [ "Jane Doe", account_memory_path(@account, jane) ],
      result[:memory].values_at(:title, :path)
    assert_equal [ "CTO" ], highlights(result)
    assert_equal [ "Acme" ], result[:neighbours].map { |neighbour| neighbour[:memory][:title] }
    assert_no_inertia_prop :memories
  end

  test "past the person's daily search allowance, web search skips the reranker's model call" do
    create_memory("Acme deal", "The Acme deal closes in March.")
    create_memory("Boston office", "Where the Acme deal was signed.")
    stub_embedding_outage
    Account::UsageDay.record(memberships(:ada_personal), assistant: "Claude",
      searches: Account::UsageDay::DAILY_LIMITS.fetch(:searches)
    )
    reranker = stub_request(:post, "https://api.openai.com/v1/responses").to_return(status: 500)
    previous = Rails.configuration.x.memory_rerank_model
    Rails.configuration.x.memory_rerank_model = "gpt-6-luna"

    get account_memories_path(@account, q: "deal")

    assert_response :success
    assert_includes inertia.props[:search][:results].map { |each|
      each[:memory][:title]
    }, "Boston office"
    assert_not_requested reranker
  ensure
    Rails.configuration.x.memory_rerank_model = previous
  end

  test "a search snippet highlights only the matched words, not the page's own bold Markdown" do
    create_memory("Plans", "Our **bold** plan sets the budget.")
    stub_embedding_outage

    get account_memories_path(@account, q: "budget")

    result = inertia.props[:search][:results].sole
    assert_equal [ "budget" ], highlights(result)
    assert_match "bold plan sets the", result[:snippet].map { |segment| segment[:text] }.join
  end

  test "search says so when only keywords could be searched" do
    stub_embedding_outage

    get account_memories_path(@account, q: "zeppelin")

    assert_response :success
    assert inertia.props[:search][:keyword_only]
    assert_empty inertia.props[:search][:results]
  end

  test "a page renders its Markdown, links, backlinks and unresolved links" do
    jane = create_memory("Jane Doe",
      "Jane is <b>CTO</b> at [[acme]].\n\n- related_to [[rails-meetup]]"
    )

    get account_memory_path(@account, jane)

    assert_response :success
    assert_inertia_component "memories/show"
    memory = inertia.props[:memory]
    assert_equal "Jane Doe", memory[:title]
    content = Nokogiri::HTML.fragment(memory[:content_html])
    assert_equal account_memory_path(@account, memories(:acme)), content.at_css("a[href]")["href"]
    assert_empty content.css("b")
    assert_equal [ "mentions", "Acme" ], memory[:links].sole.then { |link|
      [ link[:relation], link[:memory][:title] ]
    }
    assert_equal [ "rails-meetup" ], memory[:unresolved_links].map { |link| link[:slug] }

    get account_memory_path(@account, memories(:acme))
    assert_equal [ account_memory_path(@account, jane) ],
      inertia.props[:memory][:backlinks].map { |link| link[:memory][:path] }
  end

  test "a memory titled like a route word still opens its own page" do
    memory = create_memory("New", "A fresh start.")

    get account_memory_path(@account, memory)

    assert_response :success
    assert_inertia_component "memories/show"
    assert_equal "New", inertia.props[:memory][:title]
  end

  test "memories are read-only on the web: no writing, editing, restoring or downloading" do
    body = { memory: { body: page("Jane Doe", "CTO.") } }

    assert_no_difference -> { Memory::Change.count } do
      post "/accounts/#{@account.id}/memories", params: body
      assert_response :not_found
      patch "/accounts/#{@account.id}/memories/acme", params: body
      assert_response :not_found
      post "/accounts/#{@account.id}/memories/acme/restorations"
      assert_response :not_found
    end

    get "/accounts/#{@account.id}/memories/new"
    assert_response :not_found, "new is a page slug now, not a form"
    get account_memory_path(@account, memories(:acme), format: :md)
    assert_response :not_acceptable
  end

  test "a page's history arrives only when asked for" do
    get account_memory_path(@account, memories(:acme))

    assert_no_inertia_prop :history
  end

  test "a page's history lists each change with what it changed, newest first" do
    edit(memories(:acme), "Acme builds difference engines.")
    edit(memories(:acme), "Acme builds steam engines.")
    newest, older = memories(:acme).versions.to_a

    get account_memory_path(@account, memories(:acme), version: older.id)

    assert_response :success
    history = inertia.props[:history]
    assert_equal older.id, history[:open_version]
    assert_equal [ newest.id, older.id ], history[:versions].map { |version| version[:id] }
    assert_equal [ "Edit", "nightly maintenance", "Kept apart from acme-ltd" ],
      history[:versions].first.values_at(:kind_label, :origin_label, :reason)
    blocks = history[:versions].first[:blocks]
    assert_equal [ "Acme builds difference engines." ], block_texts(blocks, "removed")
    assert_equal [ "Acme builds steam engines." ], block_texts(blocks, "added")
    assert_includes block_texts(history[:versions].last[:blocks], "removed"),
      "Acme builds analytical engines."
  end

  test "another account's memories are not found" do
    get account_memory_path(@account, memories(:grace_note))
    assert_response :not_found

    get account_memory_path(accounts(:grace_personal), memories(:grace_note))
    assert_response :not_found
  end

  test "a change shows as the formatted page: tags, sources and timeline, not raw Markdown" do
    memory = create_memory("Jane Doe", "Jane runs sales.")
    edit(memory, <<~MARKDOWN)
      Jane runs sales.

      ## Facts
      - [role] VP Sales at [[acme]]. [Source: ada via the web editor, 2026-12-01]

      ## Timeline
      - **2026-12-01** | Became VP Sales. [Source: ada via the web editor, 2026-12-01]
    MARKDOWN

    get account_memory_path(@account, memory, version: memory.versions.sole.id)

    blocks = inertia.props[:history][:versions].sole[:blocks]
    added = Nokogiri::HTML.fragment(blocks.find { |block| block[:change] == "added" }[:html])
    assert_equal "role", added.at_css(".memory-tag").text
    assert_equal "ada via the web editor, 2026-12-01", added.at_css(".memory-source").text
    assert_equal "2026-12-01", added.at_css("ul.memory-timeline time")["datetime"]
    assert_no_match(/\[\[|\[role\]|\*\*|\||title:/, added.text)
    assert_equal [ "Facts", "Timeline" ], added.css("h2").map(&:text)
    assert_equal "folded", blocks.first[:change], "the unchanged first line folds away"
  end

  private
  def block_texts(blocks, change)
    blocks.select { |block| block[:change] == change }
      .map { |block| Nokogiri::HTML.fragment(block[:html]).text.strip }
  end

  def titles
    inertia.props[:memories].map { |memory| memory[:title] }
  end

  def highlights(result)
    result[:snippet].select { |segment| segment[:highlight] }.map { |segment| segment[:text] }
  end

  def page(title, text)
    "---\ntitle: #{title}\nkind: note\n---\n#{text}\n"
  end

  def edit(memory, text)
    @account.memory_changes.submit(origin: :maintenance, kind: :edit, target_slug: memory.slug,
      submitted_by: memberships(:ada_personal), markdown: page(memory.title, text),
      decision_reason: "Kept apart from [[acme-ltd]]"
    )
  end

  def create_memory(title, text)
    unit_of_work do
      @account.memories.create!(creator: memberships(:ada_personal), body: page(title, text))
    end
  end
end
