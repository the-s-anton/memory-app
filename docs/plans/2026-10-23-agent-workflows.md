# Agent workflows and verification

Status: complete; implementation and local acceptance verified.
Publication now follows the maintainer-authorized direct-to-main policy.
Date: 2026-10-23. Owner: repository maintainer.

## Outcome and scope

A new agent can find the owner, choose a focused workflow, diagnose setup and prove
a small change without reconstructing earlier chat. Acceptance: shared discoverable
skills, a short root contract, architecture/task routing, indexed durable plans,
reliable handoffs, real browser guidance and executable diagnostic/doc gates.
No application domain, generic agent runtime, external model dependency or automatic
deployment is introduced.

## Decision

Keep six small repository-owned skills in .agents/skills and link Claude discovery
to the same source. Keep architecture and conditional guidance in topic docs.
Use ordinary Ruby bin scripts and the existing Rails CI instead of an orchestration
service, global installation or auto-updating third-party workflow dependency.
A skill grants no additional external-action authority.

## Evidence

The code candidate cbd8d7b passed full local CI: nine tests / 47 assertions,
formatting, autoloading, audits, Brakeman, documentation/skill gates, local doctor
and production assets. The template intentionally has no product system test yet.

A separate clean clone was renamed to agent_rehearsal_20261023 and prepared its own
development/test databases. A native Rails-generated system test reproduced a
missing disclosure with `Capybara::ElementNotFound: Unable to find css "summary"`.
After the trial implementation, full clone CI passed; a refined browser check
passed one test / ten assertions at verified 1400px and 390px viewports. Both
screenshots were inspected. Trial UI/test changes stay outside the template.
This was a local workflow rehearsal, not an independent-agent speed benchmark.

## Publication and remaining work

The maintainer subsequently authorized direct main publication. Administrators may
publish directly; verify/image requirements remain for non-administrators and force
pushes/deletion remain disabled. No additional PR is required. Template clones need
their own repository settings. Hosted CI remains blocked by Actions billing/capacity;
that is an external verification limitation, not a passed gate.

For the later TypeScript and Solid runtime acceptance, see the
[monolith setup plan](2026-10-23-typescript-monolith.md).
