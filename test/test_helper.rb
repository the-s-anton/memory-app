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

    # Bullet's middleware only watches requests; this also fails model and job tests on an N+1.
    setup { Bullet.start_request }
    teardown do
      Bullet.perform_out_of_channel_notifications if Bullet.notification?
    ensure
      Bullet.end_request
    end
  end
end

WebMock.disable_net_connect!(allow_localhost: true)
