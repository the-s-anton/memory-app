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

    assert_equal [ "https://example.com/acme" ], inertia.props[:memory][:sources]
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
    assert_inertia_props query: "cto"
    results = inertia.props[:search][:results]
    assert_equal [ "Jane Doe", "Acme" ], results.map { |each| each[:memory][:title] }
    result = results.first
    assert_equal [ "Jane Doe", account_memory_path(@account, jane) ],
      result[:memory].values_at(:title, :path)
    assert_equal "Keyword and meaning", result[:match_label]
    assert_equal [ "CTO" ], highlights(result)
    assert_equal [ "Acme" ], result[:neighbours].map { |neighbour| neighbour[:memory][:title] }
    assert_no_inertia_prop :memories
  end

  test "a search snippet highlights only the matched words, not the page's own bold Markdown" do
    create_memory("Plans", "Our **bold** plan sets the budget.")
    stub_embedding_outage

    get account_memories_path(@account, q: "budget")

    result = inertia.props[:search][:results].sole
    assert_equal [ "budget" ], highlights(result)
    assert_match "bold** plan sets the", result[:snippet].map { |segment| segment[:text] }.join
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

  test "creating a memory from Markdown" do
    assert_difference -> { @account.memories.count } => 1 do
      post account_memories_path(@account), params: { memory: { body: page("Jane Doe", "CTO.") } }
    end

    memory = @account.memories.find_by!(slug: "jane-doe")
    assert_equal memberships(:ada_personal), memory.creator
    assert_equal [ "web", "create" ],
      [ memory.memory_changes.sole.origin, memory.memory_changes.sole.kind ]
    assert_redirected_to account_memory_path(@account, memory)
  end

  test "submitted Markdown is filtered from the request log" do
    post account_memories_path(@account), params: { memory: { body: page("Jane Doe", "CTO.") } }

    assert_equal "[FILTERED]", request.filtered_parameters.dig("memory", "body")
  end

  test "a memory titled like a route word still opens its own page" do
    post account_memories_path(@account),
      params: { memory: { body: page("New", "A fresh start.") } }
    follow_redirect!

    assert_response :success
    assert_inertia_component "memories/show"
    assert_equal "New", inertia.props[:memory][:title]
  end

  test "an invalid memory shows what to fix" do
    assert_no_difference -> { Memory.count } do
      post account_memories_path(@account), params: { memory: { body: "No frontmatter." } }
    end

    assert_redirected_to new_account_memory_path(@account)
    follow_redirect!
    assert_match "Title can't be blank", inertia.props[:errors][:body]
  end

  test "editing a memory submits a web change and keeps the old state as a version" do
    patch account_memory_path(@account, memories(:acme)),
      params: { memory: { body: page("Acme", "Acme now builds difference engines.") } }

    assert_redirected_to account_memory_path(@account, memories(:acme))
    assert_equal "Acme now builds difference engines.", memories(:acme).reload.summary
    change = memories(:acme).memory_changes.sole
    assert_equal [ "web", "edit", memberships(:ada_personal) ],
      [ change.origin, change.kind, change.submitted_by ]
    assert_equal change, memories(:acme).versions.sole.change
  end

  test "an edit that breaks a write rule shows the rule and changes nothing" do
    patch account_memory_path(@account, memories(:acme)),
      params: { memory: { body: page("Acme", "The admin password: hunter2") } }

    assert_redirected_to edit_account_memory_path(@account, memories(:acme))
    follow_redirect!
    assert_inertia_component "memories/editor"
    assert_match "secret", inertia.props[:errors][:body]
    assert_equal "Acme builds analytical engines.", memories(:acme).reload.summary
  end

  test "another account's memories are not found" do
    get account_memory_path(@account, memories(:grace_note))
    assert_response :not_found

    get account_memory_path(accounts(:grace_personal), memories(:grace_note))
    assert_response :not_found

    patch account_memory_path(accounts(:grace_personal), memories(:grace_note)),
      params: { memory: { body: page("Taken", "Over.") } }
    assert_response :not_found
    assert_equal "Compiler notes", memories(:grace_note).reload.title
  end

  test "a memory downloads as its Markdown file" do
    get account_memory_path(@account, memories(:acme), format: :md)

    assert_response :success
    assert_equal "text/markdown", response.media_type
    assert_match(/attachment; filename="acme\.md"/, response.headers["Content-Disposition"])
    assert_equal memories(:acme).body, response.body
  end

  test "another account's memory doesn't download" do
    get account_memory_path(accounts(:grace_personal), memories(:grace_note), format: :md)

    assert_response :not_found
  end

  private
  def titles
    inertia.props[:memories].map { |memory| memory[:title] }
  end

  def highlights(result)
    result[:snippet].select { |segment| segment[:highlight] }.map { |segment| segment[:text] }
  end

  def page(title, text)
    "---\ntitle: #{title}\nkind: note\n---\n#{text}\n"
  end

  def create_memory(title, text)
    @account.memories.create!(creator: memberships(:ada_personal), body: page(title, text))
  end
end
