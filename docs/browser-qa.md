# Browser QA

Use for user-facing changes. Build success and HTTP 200 are not evidence of a
working interaction. The starter includes a TypeScript disclosure integration test; add meaningful
domain-flow system tests as the product grows. Avoid tests of placeholder copy.

## Prepare

1. Run `bin/doctor --browser` in the intended checkout. Install Chrome/Chromium when
   required; `CHROME_BIN` supports a nonstandard executable for Selenium.
2. Use an isolated checkout and explicitly disposable development/test databases.
   Do not share a database between parallel browser tasks. Choose a free port;
   `PORT=3100 bin/dev` starts Rails, Vite and the job worker there.
3. Create the smallest synthetic scenario through fixtures or existing application
   interfaces. No production exports, invented user schemas or global seed resets.
4. Prefer the available browser tool. Rails system tests use headless Chrome through
   Selenium; run `bin/rails test:system` for the repeatable regression.

## Exercise

Follow the actual entry route through the intended outcome. Include an appropriate
failure/empty state, validation recovery, reload/back navigation and authorization
boundary when relevant. Check keyboard operation, focus, labels, readable contrast,
mobile overflow and at least a narrow/mobile plus desktop viewport. Record the
actual `window.innerWidth`; Chrome may clamp window resizing above the requested
mobile width. Use browser device emulation when needed and verify the viewport.

Inspect browser console and failed network requests using the available browser
inspector, plus relevant Rails logs. Capture screenshots at the meaningful states
in `tmp/agent-evidence/`; inspect the pixels before claiming visual quality. Do not
capture credentials, private emails or real customer data.

For a bug, add the smallest system/integration regression that reproduces it.
Choose lower-level tests for business edge cases that do not need a browser.
Do not replace assertions with sleeps or weaken checks to make a run green.

## Report and clean up

Record revision, route, synthetic scenario, viewport/browser, steps, observed result,
and artifact location. Separate automated coverage from manual visual evidence.
Report unavailable checks explicitly. Stop only processes started for this task;
remove temporary fixtures/probes without deleting another checkout's data.
