---
name: plan-change
description: Shape a substantial feature or architecture change into a small, testable implementation plan. Use for planning requests and changes with unresolved scope or durable boundaries; skip routine fixes.
---

# Plan change

Read AGENTS.md, docs/architecture.md and only the affected topic docs.
Establish the user outcome and observable acceptance criteria. Inspect current
owners, callers and tests before choosing an architecture. Distinguish evidence
from assumptions. Challenge scope that does not serve the outcome.

Compare meaningful alternatives, choose the simplest coherent slice, and identify
failure paths, authorization, migration/backfill and rollback needs in proportion
to risk. Ask only about an unresolved choice that changes correctness or scope.

For multi-session or durable decisions, save the plan under docs/plans/ and update
its index following docs/plans/README.md. Include focused test targets and the next
action. Do not claim a chat plan was saved. A planning-only request stops at the
reviewable plan; an authorized implementation request continues with build-change.
