# Job worker readiness for an external uptime check (the web machines' /up is process liveness
# only, and nothing on Fly checks the worker). Answers 503 when no worker has sent a heartbeat
# within Solid Queue's own alive threshold, and counts jobs that failed for good.
class Health::JobsController < ActionController::API
  def show
    alive = SolidQueue::Process.where(kind: "Worker")
      .where(last_heartbeat_at: SolidQueue.process_alive_threshold.ago..).exists?

    render status: alive ? :ok : :service_unavailable,
      json: { worker: alive ? "ok" : "missing", failed_jobs: SolidQueue::FailedExecution.count }
  end
end
