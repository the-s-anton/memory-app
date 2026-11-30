---
name: qa-flow
description: Exercise a changed user-facing flow in a real browser and capture reproducible evidence. Use for UI QA, visual checks and browser regressions; not for backend-only edits.
---

# Qa flow

Read AGENTS.md and docs/browser-qa.md. Establish revision, route, acceptance
criteria and the smallest synthetic scenario. Run bin/doctor --browser, start an
isolated local app and inspect the actual browser before drawing conclusions.

Follow docs/browser-qa.md through the user outcome, relevant failure recovery,
keyboard/focus and desktop/mobile states. Inspect screenshots, browser console,
failed requests and Rails logs with available tools. Add a meaningful repeatable
system regression for a real behavior bug rather than placeholder assertions.

Report steps, browser/viewport, observations, exact checks and artifact paths.
Distinguish manual visual review from automated coverage. If the browser cannot
run, report that limitation; a build or HTTP response cannot replace UI evidence.
Clean up only task-owned processes/data. Do not publish or deploy as part of QA.
