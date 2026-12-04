ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "inertia_rails/minitest"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/embedding_test_helper"
require_relative "test_helpers/mcp_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: ENV.fetch("PARALLEL_WORKERS", 2).to_i)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Rate limits start from zero in every test.
    setup { ActionController::Base.cache_store.clear }

    # Every test is an N+1 scan (config/initializers/prosopite.rb), so model, job and MCP tests
    # fail on one too, not only requests.
    setup { Prosopite.scan(n_plus_one_context) }
    teardown { Prosopite.finish }

    # Runs the block as one unit of work, like a request, job or MCP call in production, in an
    # N+1 scan of its own: a test that repeats a unit isn't an N+1, a query repeated inside it is.
    def unit_of_work(&)
      Prosopite.finish
      Prosopite.scan(n_plus_one_context, &)
    ensure
      Prosopite.scan(n_plus_one_context)
    end

    def n_plus_one_context
      "#{self.class}##{name}"
    end
  end
end

module ActionDispatch
  class IntegrationTest
    # Each request is a unit of work of its own.
    %i[ get post patch put delete head follow_redirect! ].each do |verb|
      define_method(verb) { |*args, **options| unit_of_work { super(*args, **options) } }
    end
  end
end

WebMock.disable_net_connect!(allow_localhost: true)
