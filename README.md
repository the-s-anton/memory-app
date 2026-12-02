# Memory

Shared Markdown memory for people and teams. Assistants such as Claude and ChatGPT
search, read and save memory through one MCP connection per person; people read it
in the web app. Every save is checked and versioned, and nightly upkeep merges
duplicates and retires outdated facts, so memory stays accurate without anyone
curating it.

A Rails 8.1 monolith: Ruby 4.0, PostgreSQL with pgvector, Solid Queue/Cache/Cable,
Inertia Rails with React 19 and the design system's shadcn/ui components, Vite,
strict TypeScript, Tailwind, RubyLLM and Minitest. Deployed on Fly.

## Where things are

- [Roadmap](docs/plans/ROADMAP.md): the current plan, what's next and every lasting
  decision. Start here for product context.
- [AGENTS.md](AGENTS.md): the working contract and topic map for code changes.
- [Architecture](docs/architecture.md): owners and runtime boundaries.
- [Deployment](docs/deployment.md): the Fly runbook. No deploy runs automatically.

## Local setup

```sh
mise install
mise exec -- bin/setup --skip-server
mise exec -- bin/doctor
mise exec -- bin/dev
```

PostgreSQL must be running with pgvector 0.8 or later. bin/dev starts Rails, Vite
and the Solid Queue worker at http://localhost:3000; `bin/rails dev:email` opens a
sample email. [Development](docs/development.md) has the details.

## Checks

```sh
mise exec -- bin/rails test
mise exec -- bin/rails test:system
mise exec -- bin/format
mise exec -- bin/ci
```

`bin/ci` run locally is the only gate; there is no hosted CI. Retrieval, write and
upkeep quality evals live in `test/evals/` and are not part of `bin/ci`.
