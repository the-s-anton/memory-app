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
    assert_select "h1", "Memories"
    assert_select "#memories li a", count: 2
    assert_select "#memories li:first-child", /Jane Doe.*Jane is CTO at Acme\./m
  end

  test "the memory list pages through older pages" do
    MemoriesController::PAGE_SIZE.times { |index| create_memory("Note #{index}", "Text #{index}.") }

    get account_memories_path(@account)
    assert_select "#memories li", count: MemoriesController::PAGE_SIZE
    assert_select "a[href=?]", account_memories_path(@account, page: 2), "Next"

    get account_memories_path(@account, page: 2)
    assert_select "#memories li", count: 1
    assert_select "#memories li", /Acme/
  end

  test "the memory list filters by kind" do
    create_memory("Jane Doe", "Jane is CTO at Acme.")

    get account_memories_path(@account, kind: "company")

    assert_select "#memories li", count: 1
    assert_select "#memories li", /Acme/
    assert_select "a[aria-current=page]", /Company/

    get account_memories_path(@account, kind: "unknown")
    assert_select "#memories li", count: 2
  end

  test "a page lists the sources its changes came from" do
    @account.memory_changes.create!(origin: :mcp, memory: memories(:acme), kind: :edit,
      status: :applied, markdown: memories(:acme).body, decision_reason: "From the website",
      source_url: "https://example.com/acme"
    )

    get account_memory_path(@account, memories(:acme))

    assert_select "#sources a[href=?]", "https://example.com/acme"
  end

  test "a merged page says which page absorbed it" do
    duplicate = create_memory("Acme Inc", "Acme again.")
    duplicate.merge_into(memories(:acme), origin: :maintenance)

    get account_memory_path(@account, duplicate)

    assert_response :success
    assert_select "[role=status]", /Merged into Acme/
    assert_select "[role=status] a[href=?]", account_memory_path(@account, memories(:acme))
  end

  test "searching the account shows ranked results with how each matched, a snippet and links" do
    jane = create_memory("Jane Doe", "Jane is CTO at [[acme]].")
    embed_synthetically(jane, synthetic_vector(1))
    stub_embeddings("cto" => synthetic_vector(1))

    get account_memories_path(@account, q: "cto")

    assert_response :success
    assert_select "input[name=q][value=cto]"
    assert_select "#search-results > li", count: 1
    assert_select "#search-results li a[href=?]", account_memory_path(@account, jane), "Jane Doe"
    assert_select "#search-results li", /Keyword and meaning/
    assert_select "#search-results li mark", "CTO"
    assert_select "#search-results li a[href=?]", account_memory_path(@account, memories(:acme)),
      "Acme"
    assert_select "#memories", count: 0
  end

  test "a search snippet highlights only the matched words, not the page's own bold Markdown" do
    create_memory("Plans", "Our **bold** plan sets the budget.")
    stub_embedding_outage

    get account_memories_path(@account, q: "budget")

    assert_select "#search-results li mark", count: 1, text: "budget"
    assert_select "#search-results li p", /bold\*\* plan sets the budget/
  end

  test "search says so when only keywords could be searched" do
    stub_embedding_outage

    get account_memories_path(@account, q: "zeppelin")

    assert_response :success
    assert_select "#search-results", count: 0
    assert_select "p", /keyword matches only/
    assert_select "p", /No memory matches/
  end

  test "a page renders its Markdown, links, backlinks and unresolved links" do
    jane = create_memory("Jane Doe",
      "Jane is <b>CTO</b> at [[acme]].\n\n- related_to [[rails-meetup]]"
    )

    get account_memory_path(@account, jane)

    assert_response :success
    assert_select "h1", "Jane Doe"
    assert_select "article a[href=?]", account_memory_path(@account, memories(:acme)), "acme"
    assert_select "article b", count: 0
    assert_select "#links", /mentions.*Acme/m
    assert_select "#unresolved-links", /rails-meetup/

    get account_memory_path(@account, memories(:acme))
    assert_select "#backlinks a[href=?]", account_memory_path(@account, jane), "Jane Doe"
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
    assert_select "h1", "New"
  end

  test "an invalid memory shows what to fix" do
    assert_no_difference -> { Memory.count } do
      post account_memories_path(@account), params: { memory: { body: "No frontmatter." } }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /Title can't be blank/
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

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /secret/
    assert_select "textarea", /hunter2/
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
  def page(title, text)
    "---\ntitle: #{title}\nkind: note\n---\n#{text}\n"
  end

  def create_memory(title, text)
    @account.memories.create!(creator: memberships(:ada_personal), body: page(title, text))
  end
end
