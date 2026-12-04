# Finds N+1 queries (any SELECT repeated from the same call stack) in development and
# tests. See docs/performance.md and https://github.com/charkost/prosopite
if Rails.env.local?
  # Scans each request in development and in system tests' app server. Other tests scan each
  # test and request themselves (test/test_helper.rb), so this one does nothing there.
  require "prosopite/middleware/rack"
  Rails.configuration.middleware.use(Prosopite::Middleware::Rack)
end

Rails.application.config.after_initialize do
  if Rails.env.local?
    Prosopite.rails_logger = true
    Prosopite.prosopite_logger = true
    Prosopite.raise = Rails.env.test?
    # Only N+1s that run through our code: a loop in a test's own assertions isn't one.
    Prosopite.focus_stack_paths = [ %r{\A(app|lib)/} ]
    # Nightly upkeep checks pages and pairs one by one by design: each check is a nearest
    # neighbour search and model call of its own, bounded by PAIR_CHECKS_PER_RUN.
    Prosopite.allow_stack_paths = [ /'Memory::Maintenance#check'/ ]
  end
end
