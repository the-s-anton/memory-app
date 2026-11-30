class Memories::ChangeJob < ApplicationJob
  queue_as :ai

  retry_on Memory::Change::StalePage, wait: :polynomially_longer, attempts: 3 do |job, _error|
    job.arguments.first.reject(:busy_page, "The page kept changing while this change was decided")
  end
  retry_on(*Memory::Change::PROVIDER_ERRORS, wait: :polynomially_longer,
    attempts: 5
  ) do |job, error|
    job.arguments.first.reject(:provider_unavailable,
      "The writer model stayed unavailable (#{error.class})"
    )
  end
  discard_on ActiveJob::DeserializationError

  def perform(change)
    change.apply
  end
end
