require "test_helper"

# config/queue.yml gives model calls their own worker; the other worker must not poll the ai
# queue too, or an AI backlog delays sign-in emails until their links expire.
class QueueConfigTest < ActiveSupport::TestCase
  WORKERS = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/queue.yml"))
    .fetch("production").fetch("workers")

  test "only the ai worker runs ai jobs, and every queue our jobs use has a worker" do
    queues = WORKERS.map { |worker| Array(worker.fetch("queues")) }
    assert queues.none? { |names| names.include?("*") }, "a wildcard worker also polls the ai queue"
    assert_equal [ [ "ai" ] ], queues.select { |names| names.include?("ai") }

    Rails.application.eager_load!
    used = (ApplicationJob.descendants + [ Turbo::Streams::BroadcastJob ]).map { |job| job.new.queue_name }
    used << (ActionMailer::Base.deliver_later_queue_name || ActiveJob::Base.default_queue_name).to_s
    used.uniq.each do |queue|
      assert_includes queues.flatten, queue
    end
  end
end
