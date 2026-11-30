---
name: review-change
description: Review a candidate diff for consequential correctness, security, data-integrity and performance issues. Use for review requests or final review of a substantial change.
---

# Review change

Read AGENTS.md and the relevant topic contract. Establish exact base and candidate
revisions; include uncommitted files when they are part of the request. Trace
changed owners and callers, not just added lines. Check authorization/account scope,
concurrency and transaction boundaries, provider failures, migration/backfill
safety, query bounds and cache invalidation as relevant.

Assess model order, semantic names, namespace ownership and concern cohesion using
docs/code-style.md; a formatter cannot establish these. Look for an existing Rails
facility before accepting a new abstraction. Check tests against user outcomes and
failure paths; reject green checks obtained by weakening meaningful assertions.

Report only actionable findings with location, concrete trigger, impact and evidence.
Separate verified defects from questions/untested risks. Fix findings when the user
has authorized repairs, then rerun checks affected by the repair. If a fresh reviewer
is available and delegation is authorized, use one for risky changes; otherwise do
an explicit second pass and disclose that it was self-review. Do not fabricate
independent review or require a team ceremony for a routine edit.
