class Account::PurgeJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(account)
    account.purge if account.deleted?
  end
end
