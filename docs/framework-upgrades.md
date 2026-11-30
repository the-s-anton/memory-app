# Stable Rails and native features

Reviewed 2026-11-13: the starter updates Rails to
[Rails 8.1.4.1](https://rubygems.org/gems/rails/versions/8.1.4.1) and affected
HTML parsing/sanitization dependencies to resolve dependency-audit findings.
The Rails release includes a
[Strong Parameters fix](https://github.com/rails/rails/security/advisories/GHSA-wm3x-v3qw-4jh3).
Framework defaults stay at 8.1. Check official releases and RubyGems again for
future upgrades; this dated note is not an evergreen latest-version claim.

Use the latest compatible stable Rails release for the starter. Do not pin Git
main or adopt prerelease defaults simply because an edge guide exists. Keep
Gemfile and Gemfile.lock current; Dependabot proposes updates for review.

For an upgrade:

1. Check official release/security notes and dependency/Ruby compatibility.
2. Use bundle update rails and bin/rails app:update. Review each generated config
   diff, especially database, queue, cookie/session, mail and asset changes.
3. For a minor release, review its new_framework_defaults initializer and set
   config.load_defaults to the target only after the changed defaults are verified.
4. Run focused compatibility regressions, bin/format, bin/ci, the production image
   build, and relevant database/worker/browser acceptance. State blocked checks.
5. Update dated documentation and source rationale.

Use the stable framework's native APIs where they serve the feature: params.expect
for request shape/allowlisting, normalizes for canonical persisted attributes,
generated authentication when needed, native rate_limit for a defined endpoint
policy, Active Job transaction-aware enqueueing, and Solid adapters for durable
work/cache/cable. Preserve Turbo/Stimulus and native asset conventions.

Evaluate new APIs against the app's actual requirements; do not add authentication,
rate limits, encryption or a new frontend framework merely to demonstrate every
release feature. Test our policy and behavior rather than the framework API itself.

## Dependency compatibility

Respect the installed dependency graph when upgrading parser or rendering gems.
If a library uses a removed API, prefer a compatible released dependency version
and document any temporary bound with an exit condition. Do not patch vendor
constants or copy another application's dependency pin without that dependency.
