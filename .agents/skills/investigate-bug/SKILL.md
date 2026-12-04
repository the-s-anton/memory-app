---
name: investigate-bug
description: Reproduce and diagnose a defect or failing check before changing code. Use for unexpected application behavior, regressions and unexplained failures.
---

# Investigate bug

Read AGENTS.md and docs/testing.md. Capture exact command, environment, revision,
expected behavior and observed failure with secrets removed. Locate the failing
boundary and its caller. Follow one supported hypothesis at a time; use bounded
logs and a minimal reproduction rather than broad speculative edits.

For a behavior bug, run a regression that fails for the observed reason before
fixing the owning cause. Do not weaken assertions, rescue broadly, suppress Prosopite
or change runtime versions to hide the failure. Distinguish an environment/setup
failure from an application defect; use bin/doctor for the former.

Run the regression green, relevant neighboring checks and bin/ci for a code fix.
Use qa-flow when the defect is browser-visible. If two attempts produce no new
evidence, stop repeating the same action: inspect a different boundary or report
the concrete blocker. Preserve diagnosis and the next action in a handoff if needed.
