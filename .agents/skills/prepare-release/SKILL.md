---
name: prepare-release
description: Prepare an already-authorized change for publication with bounded review and verification evidence. Use when asked to ship, push, prepare a PR or deploy; does not itself grant publication or deployment authority.
---

# Prepare release

Read AGENTS.md and docs/testing.md; read docs/deployment.md only for deployment.
Check status, candidate revision and diff; preserve unrelated files. Confirm the
requested destination and external actions from existing task authorization.

Review the candidate using review-change. Run required focused checks, bin/format
and bin/ci, plus qa-flow for UI changes. Repeat checks only after relevant changes
or unresolved failures. Update affected docs, plan status and handoff as needed.
Record local, hosted, image, provider and deployed
results separately. A queued/billing-blocked job is not passing.

For authorized maintainer publication, push directly to main unless the user asks
for a PR. Do not invent a PR/merge approval step. Publish only the authorized
candidate/destination, then verify the remote revision and actual hosted checks.
Change repository protection only when the user explicitly authorizes it. A push does not
imply merge or deployment authorization. For an authorized deploy follow the
runbook and verify health; retain a rollback path. If external controls block the
last step, finish unaffected work and report the exact blocker and next action.
