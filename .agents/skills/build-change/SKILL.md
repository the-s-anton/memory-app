---
name: build-change
description: Implement an authorized Rails feature or behavior change end to end with focused regression evidence. Use for application changes; use investigate-bug first when the cause of a defect is unknown.
---

# Build change

Read AGENTS.md, docs/architecture.md and docs/testing.md; load code-style.md
for Ruby/schema work and only other relevant topic docs. Check git status and
preserve unrelated changes. Define the observable outcome and exclusions.

Find owner, callers and tests. For application behavior run the smallest meaningful
failing test before implementation; preserve the actual failure. Use Rails
generators for initial components and bundle add for justified gems. Implement on
the owner without speculative layers. Run the focused test green, bin/format and
bin/ci. For UI work use qa-flow and inspect the rendered states.

Review the complete diff for boundary, authorization, data-integrity and query
regressions. Update owning docs/plan when contracts change. Report revision and
exact evidence; do not turn a passed test into a production/performance claim.
If work spans sessions, save a handoff using docs/handoffs/README.md.
Publication follows prepare-release and existing task authorization.
