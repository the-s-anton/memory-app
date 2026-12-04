# TDD and verification

For application behavior: reproduce with a small failing behavior test, run it and
record the actual failure, implement, then run it green. Fix the cause rather than
weakening the assertion. Configuration and documentation changes use the relevant
boot/build checks; they do not need invented unit tests.

Use Minitest, fixtures for meaningful records, and Rails native helpers. Place
tests under conventional test/models, controllers, integration, jobs, mailers and
system directories. Tests for independent bin scripts can use plain Minitest.

Test user outcomes, our authorization, canonicalization, lifecycle decisions,
concurrency and external error handling. Do not assert that a Rails association
exists, that Rails stores a value or that Solid Queue implements its own internals.
Avoid generated placeholder tests, tests mirroring private methods and exhaustive
combinations with no business meaning.

Use a focused regression for each bug. Stub HTTP with WebMock at the network
boundary; outbound requests are blocked in tests except localhost for the browser.
Keep fixtures synthetic. Use time helpers, not sleep, for time-dependent behavior.
Test transaction/concurrency boundaries using separate connections when needed.

Commands:

```sh
bin/rails test test/models/example_test.rb:12
bin/rails test
bin/rails test:system
bin/format
bin/ci
```

Prosopite raises for N+1 queries in tests: each test is a scan, and each request
or `unit_of_work { }` block is a scan of its own (see docs/performance.md). It only
sees code a test runs with representative collections; a green suite is no N+1
guarantee for paths it never exercises.
Use browser system tests for important UI interaction; a successful asset build
does not prove the flow works. Chrome/Chromium must be installed.

Tests default to a disposable <app>_test PostgreSQL database and at most two
workers (PARALLEL_WORKERS overrides). DATABASE_URL overrides Rails's database
configuration: never point a test run at retained development or production data.
bin/ci defaults to RAILS_ENV=test; do not export a production database into that shell.

bin/ci checks documentation/skill integrity, Ruby style, autoloading, gem/npm security, Brakeman,
application/system tests and a production asset build. There is no hosted CI:
bin/ci run locally is the gate before pushing to main. Build the production image
with `docker build .` before a deploy or a Dockerfile change. Do not run broader
checks repeatedly after passing unless new changes/failures justify them. Record
local, Docker and deployed evidence separately.

Starter-specific tests cover safe clone renaming and production configuration
boundaries. Solid adapters are verified by a local production smoke rehearsal,
not by a permanent test suite duplicating the libraries' own tests.

Run `bin/check-docs` after moving docs or editing skill routing. Run plain
`ruby test/doctor_test.rb` when editing the diagnostic script; these tests need no
database and cover prerequisite ordering and output redaction. `ruby test/documentation_test.rb` covers broken discovery
links and skill mirrors. Validate the actual
diagnostic against the target environment as well. Use [browser QA](browser-qa.md)
for manual evidence and [agent evaluation](agent-evaluation.md) for a clean-clone trial.

The starter system test exercises a real TypeScript/Stimulus interaction through
Vite and Rails, including keyboard activation and ARIA state. It is frontend
integration coverage, not application-domain coverage. Run npm run typecheck and
npm run lint for typed source; Vite build success alone does not check types.

Candidate `ai-*` branches run the same hosted checks as main. When hosted checks
are required before publication, verify the candidate there and fast-forward main
to the same commit. Keep local, candidate and main run results distinct.

AI integration tests use synthetic provider responses and verify the chosen durable
conversation/retry contract. They do not establish live model quality, provider
acceptance or a concurrency benchmark. See [AI applications](ai-applications.md).
