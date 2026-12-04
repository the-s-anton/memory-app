require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module MemoryApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1
    # Error pages in the app's design (ErrorsController); public/*.html are the fallback.
    config.exceptions_app = routes
    # No feature takes uploads yet, so Active Storage's unauthenticated direct-upload and blob
    # endpoints stay unrouted; turn this on with the first upload feature.
    config.active_storage.draw_routes = false

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks twilio_email])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # UUIDv7 primary keys everywhere (docs/plans/ROADMAP.md, 2026-11-30); the values
    # are assigned in config/initializers/uuid_primary_keys.rb.
    config.generators do |generate|
      generate.orm :active_record, primary_key_type: :uuid
    end
  end
end
