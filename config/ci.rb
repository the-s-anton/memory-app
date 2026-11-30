# Run using bin/ci. All database operations target the selected test database.
CI.run do
  step "Dependencies", "bundle check"
  step "Frontend dependencies", "npm ci"
  step "Database", "bin/rails db:prepare"
  step "Documentation", "bin/check-docs"
  step "Environment", "bin/doctor --browser"
  step "Style", "bin/rubocop"
  step "Architecture", "bin/architecture"
  step "TypeScript", "npm run typecheck"
  step "Frontend style", "npm run lint"
  step "Security: npm", "npm audit --audit-level=high"
  step "Autoloading", "bin/rails zeitwerk:check"
  step "Security: Gems", "bin/bundler-audit"
  step "Security: Rails", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"
  step "Tests", "bin/rails test"
  step "System tests", "bin/rails test:system"
  step "Production assets",
    "env RAILS_ENV=production SECRET_KEY_BASE_DUMMY=1 " \
      "VITE_RUBY_SKIP_ASSETS_PRECOMPILE_INSTALL=true bin/rails assets:precompile"
end
