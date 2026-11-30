# Current acceptance

The agent-first AI foundation passed local setup, formatting and full CI on
2026-11-13. Persisted tool calls and retry behavior use synthetic provider fixtures.
The existing homepage was inspected at desktop/mobile widths after making its
stylesheet an explicit entry point. See the
[AI foundation plan](plans/2026-11-13-agentic-starter.md) for exact evidence and limits.
The candidate GitHub run could not start either verify or image because of the
account billing/spending limit. This was rechecked on 2026-11-13; no hosted code
step executed. Rerun both jobs after the account restriction is resolved.

The sections below are historical acceptance snapshots and may describe earlier
frontend/runtime choices; current topic docs and code are authoritative.

# Starter acceptance

Local acceptance on 2026-10-23:

- Native Rails 8.1.4 generation on Ruby 4.0.6; PostgreSQL 18.6.
- TDD: clone renaming first failed because bin/rename did not exist, then passed.
- Production URL regression first failed with an adapter-load error instead of
  the intended configuration error, then passed after earlier validation.
- Five focused tests / 27 assertions cover our rename and deployment-setting policies.
- Full bin/ci passed: formatting, autoloading, dependency/importmap audits,
  Brakeman, tests and a production asset build without runtime secrets.
- No permanent UI business flow exists yet, so the system-test directory is empty.
  Its successful invocation is not browser coverage.
- Browser verified the starter home and Tailwind styling on localhost.
- The production web process behind Thruster returned HTTP 200 for the homepage
  and /up, with synthetic runtime settings and an explicitly disposable database.
- A clean clone renamed to StarterCloneCheck, prepared independent development/test
  databases, and booted successfully.
- Running dev:email opened a new Chrome tab titled “Your development email is
  working” at the local Letter Opener HTML file. Browser automation blocks file URLs,
  so the tab title/location were observed but its rendered contents were not inspected.
- A disposable production-mode database accepted db:prepare. Solid Cache persisted
  and read a value; Solid Cable delivered a publish/subscribe message; a separate
  bin/jobs process consumed a persisted job and wrote its result to the cache.
  The temporary probe job was removed after the rehearsal.

Primary local logs: /tmp/rails-starter-{setup,ci,rename-red,settings-red,prod-prepare,
prod-smoke,worker}.log. Temporary logs are machine-local and may expire.

GitHub CI separately builds the production Docker image. The initial hosted run
was blocked before its jobs started by the account's billing/spending limitation.
Docker is not installed on this host, so the Linux image build remains unverified.
Inspect the current commit's Actions run after resolving the account limitation;
local success does not establish hosted success.
Fly provisioning/deployment, SMTP provider acceptance, S3 acceptance, backup restore
and load testing require each real app's resources. No such resources were created.

Engineering-policy follow-up on 2026-10-23: house formatting and naming cops passed,
full local bin/ci passed, and runtime inspection confirmed Bullet's three detectors
and test exception notifier are active. Model ordering, domain names and concern
cohesion remain explicit review requirements; linters do not establish their quality.

Agent-workflow follow-up on 2026-10-23: full local CI passed with nine tests /
47 assertions, local boot/browser diagnosis, 50 Ruby files formatted, and shared
skill/doc integrity gates. A separate clean-clone rehearsal passed setup and full
CI; a temporary generated browser regression then passed ten assertions at verified
1400px/390px viewports, with screenshots inspected. Its trial UI/test are excluded
from the template. See the [implementation plan](plans/2026-10-23-agent-workflows.md).
This is local workflow evidence, not live client skill-discovery or speed proof.
Main branch gates are configured; hosted CI still reports an account billing/spending
restriction before jobs execute. No Linux image or deployment success is claimed.
