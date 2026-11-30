require "test_helper"
require "ruby_llm/test_helper"

class Memories::ChangeJobTest < ActiveJob::TestCase
  include RubyLLM::TestHelper

  setup do
    stub_embedding_outage
    @change = accounts(:ada_personal).memory_changes.create!(origin: :mcp,
      submitted_by: memberships(:ada_personal),
      markdown: "---\ntitle: Grace Hopper\nkind: person\n---\nGrace advises Acme.\n"
    )
  end

  test "a provider that stays down rejects the change once retries run out" do
    stub_replies RubyLLM::ServiceUnavailableError.new("Down")

    perform_enqueued_jobs { Memories::ChangeJob.perform_later(@change) }

    assert @change.reload.rejected?
    assert_match(/\Aprovider_unavailable: /, @change.decision_reason)
    assert_not Memory.exists?(slug: "grace-hopper")
  end
end
