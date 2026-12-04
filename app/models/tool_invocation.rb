# Audit trail of assistant tool calls: who called which tool, how it went and how long it took.
# Results are never stored, and arguments are filtered (submitted Markdown lives on its change).
class ToolInvocation < ApplicationRecord
  STATUSES = { succeeded: "succeeded", failed: "failed" }.freeze
  FILTERED_ARGUMENTS = %i[ markdown body ].freeze
  # Kept out of request logs, but the members' own audit trail keeps what was searched for.
  KEPT_ARGUMENTS = %i[ query ].freeze
  # An audit trail, not a copy: long values (a pasted fact, a padded slug) are cut.
  ARGUMENT_LENGTH_LIMIT = 500

  enum :status, STATUSES, validate: true

  belongs_to :account
  belongs_to :membership

  # Runs the block and records the call; the block's value is returned either way.
  def self.record(membership:, tool:, arguments:)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    outcome = yield
    status = outcome.respond_to?(:error?) && outcome.error? ? :failed : :succeeded
    outcome
  rescue StandardError
    status = :failed
    raise
  ensure
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    create!(account: membership.account, membership: membership, tool: tool,
      status: status, duration_ms: (elapsed * 1000).round, arguments: filter(arguments)
    )
  end

  def self.filter(arguments)
    arguments = arguments.deep_stringify_keys
    filters = Rails.application.config.filter_parameters + FILTERED_ARGUMENTS
    ActiveSupport::ParameterFilter.new(filters).filter(arguments)
      .merge(arguments.slice(*KEPT_ARGUMENTS.map(&:to_s)))
      .transform_values do |value|
        value.is_a?(String) ? value.truncate(ARGUMENT_LENGTH_LIMIT) : value
      end
  end
  private_class_method :filter
end
