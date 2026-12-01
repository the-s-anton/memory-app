# Rails Starter

A reusable Rails 8.1 monolith for new apps. Ruby 4.0.10, PostgreSQL, Hotwire,
Vite, strict TypeScript, Tailwind, Solid Queue/Cache/Cable, Bullet, Letter Opener
RubyLLM and Minitest. One Rails deployment; Node builds the frontend, PostgreSQL runs the
Solid adapters. No Redis is required.

## Start a new app

Use GitHub's **Use this template** to create a repository with fresh history, then:

```sh
git clone YOUR_NEW_REPOSITORY my_app
cd my_app
mise install
mise exec -- bin/rename my_app
mise exec -- bin/setup --skip-server
mise exec -- bin/doctor
mise exec -- bin/dev
```

Install PostgreSQL and start it first. On macOS, `brew install postgresql@18`
and `brew services start postgresql@18` are one option. A normal local role
must have permission to create development/test databases.

bin/dev starts Rails, Vite and the Solid Queue worker. Open http://localhost:3000. Run `mise exec -- bin/rails dev:email` to open a
local sample email in a browser tab. No SMTP account is needed in development.

If cloning directly instead of using the template, remove the old Git remote and
connect your new repository before pushing. Renaming edits application/database
identifiers; it never renames or deletes existing databases.

## Working commands

```sh
mise exec -- bin/rails test test/rename_test.rb
mise exec -- bin/rails test
mise exec -- npm run typecheck
mise exec -- bin/rails test:system
mise exec -- bin/format
mise exec -- bin/ci
```

See [AGENTS.md](AGENTS.md) for the small agent entry point and topic map.
[Development](docs/development.md) covers setup, [testing](docs/testing.md) covers TDD,
and [deployment](docs/deployment.md) covers the Fly production runbook.

The starter includes deployment configuration, not a provisioned production service.
Each app needs its own Fly name, managed PostgreSQL, secrets, email provider and
upload storage if used. No deployment runs automatically.

## Agent onboarding

Read [AGENTS.md](AGENTS.md), then the [architecture map](docs/architecture.md).
Select one [task workflow](docs/agent-workflow.md); do not load every document.
Run `bin/doctor` to diagnose boot and dependencies, or `bin/doctor --browser`
for UI work. It prints no command output or credentials and changes no database.

Durable technical plans belong in the [plan index](docs/plans/README.md).
Unfinished execution state follows the [handoff format](docs/handoffs/README.md).
The [browser QA guide](docs/browser-qa.md) defines real-flow evidence, and the
[onboarding evaluation](docs/agent-evaluation.md) checks the workflow from a clean clone.

Frontend code lives in app/javascript as TypeScript, with automatic Stimulus
controller discovery. Tailwind builds through Vite. `bin/format` covers Ruby and
frontend code; `bin/ci` includes type checking, linting, audits and the browser
integration. See [frontend](docs/frontend.md) for conventions and npm packages.

## AI foundation

RubyLLM supplies persisted chats, messages, tool calls/results and usage records.
The starter includes a background reply job and an explicit model-registry refresh
job. Setup loads packaged model metadata; no provider key is needed to boot or run CI.
Configure a provider secret only when using inference. No public AI endpoint,
authentication model or sandbox is enabled by default.

Read [AI applications](docs/ai-applications.md) for prompts, structured output,
privacy, durable jobs and measured scaling; [MCP development](docs/mcp.md) covers
scoped tools, approvals and programmatic execution. [Interface patterns](docs/interface-patterns.md)
and [guideline coverage](docs/guideline-coverage.md) explain the reusable design and
engineering contracts.
