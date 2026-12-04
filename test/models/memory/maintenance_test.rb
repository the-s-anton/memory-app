require "test_helper"
require "ruby_llm/test_helper"

class Memory::MaintenanceTest < ActiveSupport::TestCase
  include RubyLLM::TestHelper
  include ActiveJob::TestHelper

  JANE_CTO = <<~MARKDOWN
    ---
    title: Jane Doe
    kind: person
    aliases: [Jane D.]
    ---
    Jane is CTO at Acme.

    ## Facts
    - [role] CTO at Acme [Source: Ada, 2026-11-01]

    ## Timeline
    - **2026-11-01** | Met at the Rails meetup [Source: Ada, 2026-11-01]
  MARKDOWN
  JANE_CHEF = <<~MARKDOWN
    ---
    title: Jane Doe
    kind: person
    ---
    Jane is a pastry chef in Lyon.

    ## Facts
    - [role] Pastry chef in Lyon [Source: Ada, 2026-11-20]

    ## Timeline
    - **2026-11-20** | Opened a bakery [Source: Ada, 2026-11-20]
  MARKDOWN
  EMAIL_FACT = "- [contact] jane@acme.example [Source: Ada, 2026-11-25]\n"
  MERGED_JANE = <<~MARKDOWN
    ---
    title: Jane Doe
    kind: person
    aliases: []
    ---
    Jane is CTO at Acme and runs a bakery in Lyon.

    ## Facts
    - [role] CTO at Acme [Source: Ada, 2026-11-01]
    - [role] Pastry chef in Lyon [Source: Ada, 2026-11-20]
    - [contact] jane@acme.example [Source: Ada, 2026-11-25]

    ## Timeline
    - **2026-11-20** | Opened a bakery [Source: Ada, 2026-11-20]
    - **2026-11-01** | Met at the Rails meetup [Source: Ada, 2026-11-01]
  MARKDOWN

  setup do
    @membership = memberships(:ada_personal)
    @account = @membership.account
    stub_embedding_outage
  end

  test "a run refreshes the account's open pages, even when it changes nothing" do
    account = accounts(:analytical_engine)

    assert_turbo_stream_broadcasts [ account, :memory ], count: 1 do
      perform_enqueued_jobs { Memory::Maintenance.new(account).run }
    end
  end

  test "pages with the same content merge into the older one without asking the model" do
    original = create_page("Pricing", "Pilots cost 500 a month.", kind: "note")
    copy = travel(1.hour) { create_page("Pilot pricing", "Pilots cost 500 a month.", kind: "note") }
    stub_replies RuntimeError.new("The merge model must not be called")

    maintain

    assert_equal [ "archived", original ], [ copy.reload.status, copy.merged_into ]
    assert original.reload.active?
    assert_equal [ "Pilot pricing" ], original.aliases
    assert_equal %w[ merge ], original.memory_changes.map(&:kind)
    assert @account.memory_changes.maintenance.applied.exists?(memory: copy, kind: "archive")
  end

  test "two people with the same name and no shared identifier stay separate and get linked" do
    cto, chef = create_janes
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)

    maintain

    assert [ cto, chef ].all? { |page| page.reload.active? }
    assert_includes chef.body, "- related_to [[jane-doe]]"
    assert_equal [ cto ], chef.links.related_to.map(&:target)
    assert_equal [ "maintenance", "edit" ], chef.memory_changes.applied.sole.then {
      [ it.origin, it.kind ]
    }
    assert_empty cto.versions
  end

  test "the reporter's email in a source note is not an identifier of the person" do
    reported = "- [hobby] Climbing [Source: ada@example.com via chat, 2026-11-25]\n"
    cto, chef = create_janes(fact: reported)
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)

    maintain

    assert [ cto, chef ].all? { |page| page.reload.active? }
  end

  test "a shared email merges the newer person into the older and keeps both bodies in versions" do
    cto, chef = create_janes(fact: EMAIL_FACT)
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)

    maintain

    assert_equal [ "archived", cto ], [ chef.reload.status, chef.merged_into ]
    assert_equal MERGED_JANE.sub("aliases: []", "aliases:\n- Jane D."), cto.reload.body
    assert_equal [ "Jane D." ], cto.aliases
    assert_equal [ JANE_CTO.sub("## Timeline", "#{EMAIL_FACT}\n## Timeline") ],
      cto.versions.map(&:body)
    assert_equal [ chef_body(EMAIL_FACT) ], chef.versions.map(&:body)
    assert_equal [ "merge", "maintenance", 0.95 ], cto.versions.sole.change.then {
      [ it.kind, it.origin, it.confidence ]
    }
    assert_equal [ "archive", "Merged into [[jane-doe]]" ], chef.versions.sole.change.then {
      [ it.kind, it.decision_reason ]
    }
  end

  test "a merge strikes through a fact the newer page replaced instead of keeping both as true" do
    cto, globex = create_janes(fact: EMAIL_FACT)
    globex.update!(body: <<~MARKDOWN)
      ---
      title: Jane Doe
      kind: person
      ---
      Jane left Acme and is VP Engineering at Globex.

      ## Facts
      - [role] VP Engineering at Globex since 2026-11-15 [Source: Ada, 2026-11-28]
      #{EMAIL_FACT}
      ## Timeline
      - **2026-11-15** | Left Acme for Globex [Source: Ada, 2026-11-28]
    MARKDOWN
    merged = <<~MARKDOWN
      ---
      title: Jane Doe
      kind: person
      ---
      Jane is VP Engineering at Globex; she was CTO at Acme until November 2026.

      ## Facts
      - ~~[role] CTO at Acme~~ [Source: Ada, 2026-11-01]
      - [role] VP Engineering at Globex since 2026-11-15 [Source: Ada, 2026-11-28]
      #{EMAIL_FACT}
      ## Timeline
      - **2026-11-15** | Left Acme for Globex [Source: Ada, 2026-11-28]
      - **2026-11-01** | Met at the Rails meetup [Source: Ada, 2026-11-01]
    MARKDOWN
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: merged)

    maintain

    assert_equal [ "archived", cto ], [ globex.reload.status, globex.merged_into ]
    assert_includes cto.reload.body, "- ~~[role] CTO at Acme~~ [Source: Ada, 2026-11-01]"
  end

  test "a merge that rewords a fact while striking it through is refused" do
    cto, chef = create_janes(fact: EMAIL_FACT)
    stub_merge(same_subject: true, confidence: 0.95,
      merged_markdown: MERGED_JANE.sub("- [role] CTO at Acme", "- ~~[role] Chief at Acme~~")
    )

    maintain

    assert_equal [ "active", "active" ], [ cto.reload.status, chef.reload.status ]
  end

  test "the merge model is told when each page last changed, to know which facts are newer" do
    create_janes(fact: EMAIL_FACT)
    RubyLLM.config.openai_api_key = "synthetic-test-key"
    stub_request(:post, "https://api.openai.com/v1/responses").to_return(status: 400, body: "{}")

    maintain

    assert_requested(:post, "https://api.openai.com/v1/responses", at_least_times: 1) do |request|
      prompt = JSON.parse(request.body).dig("input", 1, "content")
      prompt.include?(%(slug="jane-doe" updated="#{Date.current.iso8601}"))
    end
  end

  test "a merge repoints links to the archived page, and later edits keep them repointed" do
    cto, chef = create_janes(fact: EMAIL_FACT)
    bakery = create_page("Lyon bakery", "Run by [[jane-doe-2]].", kind: "company")
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)

    maintain

    assert_equal [ cto ], bakery.links.map(&:target)
    bakery.update!(body: bakery.body.sub("Run by", "Owned by"))
    assert_equal [ cto ], bakery.links.reload.map(&:target)
    assert_equal [ "jane-doe-2" ], bakery.links.map(&:target_slug)
  end

  test "a decided pair isn't sent to the model again until its evidence changes" do
    cto, chef = create_janes
    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)
    maintain

    stub_replies RuntimeError.new("A decided pair must not be checked again")
    travel(1.day) { maintain }
    assert [ cto, chef ].all? { |page| page.reload.active? }

    stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)
    travel(2.days) do
      [ cto, chef ].each do |page|
        unit_of_work do
          page.update!(body: page.body.sub("## Timeline", "#{EMAIL_FACT}\n## Timeline"))
        end
      end
      maintain
    end
    assert_equal cto, chef.reload.merged_into
  end

  test "an uncertain same-subject answer links the pages instead of merging them" do
    cto, chef = create_janes(fact: EMAIL_FACT)
    stub_merge(same_subject: true, confidence: 0.6, merged_markdown: MERGED_JANE)

    maintain

    assert chef.reload.active?
    assert_equal [ cto ], chef.links.related_to.map(&:target)
  end

  test "pages the model calls different subjects are left alone" do
    cto, chef = create_janes(fact: EMAIL_FACT)
    stub_merge(same_subject: false, confidence: 0.9, merged_markdown: "")

    maintain

    assert_empty chef.reload.links.related_to
    assert_empty @account.memory_changes.maintenance
  end

  test "a merge keeps both pages' timeline lines, newest first, even ones the model left out" do
    cto, _chef = create_janes(fact: EMAIL_FACT)
    stub_merge(same_subject: true, confidence: 0.95,
      merged_markdown: MERGED_JANE.sub(/^- \*\*2026-11-01.*\n/, "")
    )

    maintain

    assert_equal [
      "- **2026-11-20** | Opened a bakery [Source: Ada, 2026-11-20]",
      "- **2026-11-01** | Met at the Rails meetup [Source: Ada, 2026-11-01]"
    ], cto.reload.timeline_lines
  end

  test "invalid model output changes nothing" do
    cto, chef = create_janes(fact: EMAIL_FACT)

    [
      "not json",
      { same_subject: "yes", confidence: 0.9, merged_markdown: MERGED_JANE, reason: "r" }.to_json,
      merge_json(same_subject: true, confidence: 0.95,
        merged_markdown: MERGED_JANE.sub(" [Source: Ada, 2026-11-25]", "")
      ),
      merge_json(same_subject: true, confidence: 0.95,
        merged_markdown: MERGED_JANE.sub(/^- \[role\] Pastry.*\n/, "")
      ),
      merge_json(same_subject: true, confidence: 0.95, merged_markdown: ""),
      merge_json(same_subject: false, confidence: 0.9, merged_markdown: "", reason: "")
    ].each do |reply|
      stub_replies reply
      @account.update!(memories_maintained_at: nil)
      maintain

      assert [ cto, chef ].all? { |page| page.reload.active? }, reply
      assert_empty Memory::Version.where(memory: [ cto, chef ]), reply
      assert_empty @account.memory_changes.maintenance.applied, reply
    end
  end

  test "a close neighbour of a kind without identifiers merges on a confident answer" do
    atlas = create_page("Project Atlas", "Atlas rebuilds billing.", kind: "project")
    billing = travel(1.hour) { create_page("Billing rewrite", "Ships in Q1.", kind: "project") }
    hiring = create_page("Hiring plan", "Two engineers.", kind: "project")
    atlas.update_columns(embedding: synthetic_vector(0))
    billing.update_columns(embedding: synthetic_vector(0))
    hiring.update_columns(embedding: synthetic_vector(5))
    merged = "---\ntitle: Project Atlas\nkind: project\n---\nAtlas rebuilds billing; ships in Q1.\n"
    stub_replies merge_json(same_subject: true, confidence: 0.9, merged_markdown: merged),
      RuntimeError.new("Only the close pair is checked")

    maintain

    assert_equal atlas, billing.reload.merged_into
    assert_equal [ "Billing rewrite" ], atlas.reload.aliases
    assert hiring.reload.active?
  end

  test "different people whose text matches are not merged without the model and an identifier" do
    bob = create_page("Bob Smith", "Met at the Rails meetup.", kind: "person")
    alice = travel(1.hour) do
      create_page("Alice Jones", "Met at the Rails meetup.", kind: "person")
    end
    stub_merge(same_subject: false, confidence: 0.9, merged_markdown: "")

    maintain

    assert [ bob, alice ].all? { |page| page.reload.active? }
  end

  test "pairs left unchecked when a run reaches its model call limit are checked next run" do
    create_janes
    atlas = create_page("Atlas", "Atlas rebuilds billing.", kind: "project")
    travel(1.hour) { create_page("Atlas", "A hiking app.", kind: "project") }
    stub_merge(same_subject: false, confidence: 0.9, merged_markdown: "")
    stub_const(Memory::Maintenance, :PAIR_CHECKS_PER_RUN, 1) do
      travel(2.hours) { maintain }
      assert_equal 1, @account.memory_pair_decisions.count

      travel(1.day) { maintain }
      assert_equal 2, @account.memory_pair_decisions.count
    end
    assert atlas.reload.active?
  end

  test "a page embedded after a run gets its neighbours checked next run" do
    atlas = create_page("Project Atlas", "Atlas rebuilds billing.", kind: "project")
    billing = travel(1.hour) { create_page("Billing rewrite", "Ships in Q1.", kind: "project") }
    travel(2.hours) { maintain }

    travel(3.hours) do
      stub_embeddings { synthetic_vector(0) }
      [ atlas, billing ].each { |page| unit_of_work { page.embed } }
      stub_merge(same_subject: false, confidence: 0.9, merged_markdown: "")
      maintain
    end

    assert_equal 1, @account.memory_pair_decisions.count
  end

  test "a related link that can't be written is not remembered as decided" do
    cto, chef = create_janes
    padding = "x" * (Memory::BODY_LENGTH_LIMIT - Memory.without_timeline(chef.body).length - 5)
    chef.update_columns(body: chef.body.sub("Jane is a pastry chef",
      "#{padding} Jane is a pastry chef"
    )
                       )
    stub_merge(same_subject: true, confidence: 0.6, merged_markdown: MERGED_JANE)

    maintain

    assert_empty chef.reload.links.related_to
    assert_not Memory::PairDecision.exists?(memory: [ cto, chef ])
  end

  test "a shared company page or a reporter's source link doesn't identify a person" do
    [
      "- [employer] https://linkedin.com/company/acme [Source: Ada, 2026-11-25]\n",
      "- [hobby] Climbing ([source](https://linkedin.com/in/ada-reporter))\n"
    ].each do |fact|
      cto, chef = create_janes(fact:)
      stub_merge(same_subject: true, confidence: 0.95, merged_markdown: MERGED_JANE)

      maintain

      assert [ cto, chef ].all? { |page| page.reload.active? }, fact
      unit_of_work { Memory.where(id: [ cto, chef ]).destroy_all }
    end
  end

  test "link repair resolves links whose page now exists" do
    meetup = create_page("Rails meetup", "A monthly meetup.", kind: "topic")
    jane = create_page("Jane Doe", "Met at [[rails-meetup]].", kind: "person")
    jane.links.update_all(target_id: nil)
    stub_replies RuntimeError.new("No pair to check")

    maintain

    assert_equal [ meetup ], jane.links.reload.map(&:target)
  end

  private
  def maintain
    unit_of_work { Memory::Maintenance.new(@account).run }
  end

  def create_page(title, text, kind:)
    unit_of_work do
      @account.memories.create!(creator: @membership,
        body: "---\ntitle: #{title}\nkind: #{kind}\n---\n#{text}\n"
      )
    end
  end

  def create_janes(fact: "")
    cto = unit_of_work do
      @account.memories.create!(creator: @membership,
        body: JANE_CTO.sub("## Timeline", "#{fact}\n## Timeline")
      )
    end
    chef = travel(1.hour) do
      unit_of_work { @account.memories.create!(creator: @membership, body: chef_body(fact)) }
    end
    [ cto, chef ]
  end

  def chef_body(fact)
    JANE_CHEF.sub("## Timeline", "#{fact}\n## Timeline")
  end

  def stub_merge(**answer)
    stub_replies merge_json(**answer)
  end

  def merge_json(same_subject:, confidence:, merged_markdown:, reason: "Same Jane")
    { same_subject:, confidence:, merged_markdown:, reason: }.to_json
  end
end
