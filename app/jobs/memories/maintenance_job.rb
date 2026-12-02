# Nightly (config/recurring.yml): without an account it enqueues one run per account, so one
# account's model calls and retries never hold up another's.
class Memories::MaintenanceJob < ApplicationJob
  queue_as :ai

  limits_concurrency to: 1, key: ->(account = nil) { account }
  retry_on(*Memory::Change::PROVIDER_ERRORS, wait: :polynomially_longer, attempts: 3)
  discard_on ActiveJob::DeserializationError

  def perform(account = nil)
    if account
      Memory::Maintenance.new(account).run
    else
      Account.active.find_each { |each_account| self.class.perform_later(each_account) }
    end
  end
end
