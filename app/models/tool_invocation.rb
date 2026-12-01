# Audit trail of assistant tool calls: who called which tool, how it went and how long it took.
# Results are never stored, and arguments are filtered (submitted Markdown lives on its change).
class ToolInvocation < ApplicationRecord
  STATUSES = { succeeded: "succeeded", failed: "failed" }.freeze
  FILTERED_ARGUMENTS = %i[ markdown ].freeze

  enum :status, STATUSES, validate: true

  belongs_to :account
  belongs_to :membership

  # Runs the block and records the call in each membership's account it reached; the block's
  # value is returned either way.
  def self.record(memberships:, tool:, arguments:)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    outcome = yield
    status = outcome.respond_to?(:error?) && outcome.error? ? :failed : :succeeded
    outcome
  rescue StandardError
    status = :failed
    raise
  ensure
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    memberships.each do |membership|
      create!(account_id: membership.account_id, membership: membership, tool: tool,
        status: status, duration_ms: (elapsed * 1000).round, arguments: filter(arguments)
      )
    end
  end

  def self.filter(arguments)
    filters = Rails.application.config.filter_parameters + FILTERED_ARGUMENTS
    ActiveSupport::ParameterFilter.new(filters).filter(arguments.deep_stringify_keys)
  end
  private_class_method :filter
end
