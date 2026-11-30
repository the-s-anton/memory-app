require "test_helper"

class Memory::LinkableTest < ActiveSupport::TestCase
  setup do
    @membership = memberships(:ada_personal)
    @atlas = create_memory("Project Atlas", kind: "project")
    @old_pricing = create_memory("Pilot pricing October 2026")
  end

  test "relation lines and inline references become typed links" do
    jane = create_memory("Jane Doe", kind: "person", text: <<~TEXT)
      Jane runs infrastructure at [[acme]] and often brings up [[Project Atlas]].

      ## Relations
      - works_at [[acme]]
      - part_of [[project-atlas]]
      - related_to [[project-atlas]]
      - supersedes [[pilot-pricing-october-2026]]
    TEXT

    assert_equal [
      [ "mentions", memories(:acme) ],
      [ "mentions", @atlas ],
      [ "part_of", @atlas ],
      [ "related_to", @atlas ],
      [ "supersedes", @old_pricing ],
      [ "works_at", memories(:acme) ]
    ], jane.links.includes(:target).map { |link| [ link.relation, link.target ] }
      .sort_by { |relation, target| [ relation, target.slug ] }
    assert_equal [ jane ], memories(:acme).backlinks.map(&:source).uniq
  end

  test "an unknown slug stays unresolved until a page with that slug exists" do
    jane = create_memory("Jane Doe",
      text: "Met at [[rails-meetup]].\n\n- related_to [[rails-meetup]]"
    )

    assert_equal %w[ rails-meetup rails-meetup ], jane.links.unresolved.map(&:target_slug)

    meetup = create_memory("Rails meetup")

    assert_equal [ meetup ], jane.links.reload.map(&:target).uniq
    assert_empty jane.links.unresolved
  end

  test "editing the page rebuilds its parsed links" do
    jane = create_memory("Jane Doe", text: "- works_at [[acme]]")

    jane.update!(body: jane.body.sub("- works_at [[acme]]", "- related_to [[project-atlas]]"))

    assert_equal [ [ "related_to", @atlas ] ], jane.links.map { |link|
      [ link.relation, link.target ]
    }
  end

  test "a page does not link to itself or to another account's pages" do
    jane = create_memory("Jane Doe", text: "Jane is [[jane-doe]]. See [[compiler-notes]].")

    assert_equal [ [ "compiler-notes", nil ] ], jane.links.map { |link|
      [ link.target_slug, link.target ]
    }
  end

  private
  def create_memory(title, kind: "note", text: "About #{title}.")
    @membership.account.memories.create!(
      creator: @membership,
      body: "---\ntitle: #{title}\nkind: #{kind}\n---\n#{text}\n"
    )
  end
end
