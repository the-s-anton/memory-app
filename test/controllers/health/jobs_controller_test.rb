require "test_helper"

class Health::JobsControllerTest < ActionDispatch::IntegrationTest
  test "answers ok while a worker's heartbeat is recent, with failed jobs counted" do
    worker(heartbeat: 1.minute.ago)

    get health_jobs_path

    assert_response :success
    assert_equal({ "worker" => "ok", "failed_jobs" => 0 }, response.parsed_body)
  end

  test "answers 503 when no worker has a recent heartbeat, so an uptime check alerts" do
    worker(heartbeat: 10.minutes.ago)

    get health_jobs_path

    assert_response :service_unavailable
    assert_equal "missing", response.parsed_body["worker"]
  end

  private
  def worker(heartbeat:)
    SolidQueue::Process.create!(kind: "Worker", name: "worker-#{SecureRandom.hex(4)}", pid: 1,
      hostname: "test", last_heartbeat_at: heartbeat
    )
  end
end
