# Working contract

This is a conventional Rails monolith: PostgreSQL, Hotwire, Vite, TypeScript, Tailwind,
Minitest and Solid Queue/Cache/Cable. Always use `bin/rails generate` (or `bin/rails g`)
for initial models, controllers, jobs, mailers, channels and migrations. Inspect
and refine generated output; never hand-create their initial structure. Convert generated
Stimulus JavaScript to TypeScript following docs/frontend.md. Always use
`bundle add` for justified gems, then commit Gemfile.lock.

## Change loop

1. Check status/revision. On first orientation read [Architecture](docs/architecture.md).
   Select the matching [workflow](docs/agent-workflow.md); load only relevant topic docs.
   Inspect the owner, callers and existing tests.
2. For changed application behavior, write the smallest meaningful failing test and
   run it before implementation. Preserve the actual failing assertion or trace.
3. Implement on the owning record or boundary. Run the focused test, then `bin/format`
   and `bin/ci` before publication. Review the diff.
4. Report behavior changed, verification and remaining limitations. Update the owning
   document when a durable contract changes.

Test our decisions, business behavior and integrations; do not test that Rails
associations, validations, routing or third-party libraries work as documented.
Local tests use disposable data. Run and fix scoped checks without repeated permission.

## Boundaries

- Follow the user's publication destination. Authorized maintainer work goes directly
  to main; open a PR only when requested. A push does not authorize deployment.
- Preserve unrelated work. No force pushes, merges, deployments or infrastructure
  provisioning without task authorization. Read-only checks and local fixes are routine.
- Never expose or commit credentials, customer data, cookies, local emails or .env contents.
- For Ruby/application changes follow [Code style](docs/code-style.md): one declaration
  order for every class, framework file suffixes, owner namespaces and trait concerns.
- Vanilla Rails, 37signals style (Fizzy is the reference): CRUD goes through the parent's
  association (`account.subscriptions.create!`) and the child's validations and callbacks
  handle what follows; state changes are verbs on the record (`@card.close` from
  `Cards::ClosuresController#create`). Parents know their children but never contain their
  business. Split large records into trait concerns in `app/models/concerns/<record>/`.
- Trust the data model: validate untrusted input once at its boundary, then rely on NOT NULL,
  foreign keys, validations and enums. No `&.`, `try`, `rescue` or `presence ||` guards on
  values the schema guarantees.
- One source of truth: each business rule has one owner (model predicate, scope, constant);
  no hardcoded meaningful values; every internal URL comes from a Rails route helper.
- A non-CRUD verb becomes a resource (`Matters::ClosuresController#create`), not a custom action.
- Models own business behavior; controllers translate HTTP and authorize access.
  Jobs coordinate retryable work. Keep framework conventions; avoid speculative service layers.
- Normalize external input once at its owning boundary. Internal code consumes canonical values.
- For queries/counts/collections follow [Performance](docs/performance.md).
  Fix Prosopite N+1 findings, bound reads and use counter caches where repeated counts justify them.
- Prefer `rg --files`, then bounded `rg -n` and targeted reads. Do not load the entire
  repo or every document. Code and current command output outrank old notes.
- Keep this entry point short. Put new domain rules beside their authoritative code
  or topic doc. Do not accumulate completed-task logs here.

## Brand, URLs and design system

- Never scatter brand names, domains, email addresses, external URLs or repeated
  product settings through templates, Ruby or TypeScript. Define named constants
  or Rails configuration at one owning boundary; use environment settings for
  deployment-specific values. See [Code style](docs/code-style.md).
- Always generate application URLs with Rails route helpers (`*_path`, `*_url`,
  `polymorphic_path` or `url_for`). Pass generated URLs to TypeScript through
  typed Stimulus values/data attributes or server JSON. Never concatenate paths,
  hardcode internal URLs or maintain a parallel frontend route map.
- Every UI must use one coherent design system end to end: shared tokens, reusable
  components and consistent interaction states. Use Tailwind utilities and its
  configured scale; no arbitrary values such as `text-[13px]`, `p-[7px]` or
  `bg-[#123456]`, inline styling or one-off CSS that bypasses tokens. Extend the
  central Tailwind theme when the built-in scale cannot express a real design need.
  Follow [Frontend](docs/frontend.md) for tokens, components and strict TypeScript.

## Topic map

| Task | Read |
| --- | --- |
| What to build now, product versions and decisions | [Roadmap](docs/plans/ROADMAP.md), [review rules](REVIEW.md) |
| First orientation, ownership and runtime boundaries | [Architecture](docs/architecture.md) |
| Durable technical plan or resume unfinished work | [Plans](docs/plans/README.md), [handoffs](docs/handoffs/README.md) |
| Browser QA or visual verification | [Browser QA](docs/browser-qa.md) |
| First clone, local setup, email | [Development](docs/development.md) |
| Model, controller, job, schema or security | [Code style](docs/code-style.md) |
| Test strategy, regression, CI | [Testing](docs/testing.md) |
| Queries, counter caches, caching, latency | [Performance](docs/performance.md) |
| Stable Rails versions and upgrade checks | [Framework upgrades](docs/framework-upgrades.md) |
| TypeScript, Vite, Hotwire and Tailwind | [Frontend](docs/frontend.md) |
| Fly, PostgreSQL, secrets, uploads, recovery | [Deployment](docs/deployment.md) |
| Forms, settings, charts and public content | [Interface patterns](docs/interface-patterns.md) |
| AI persistence, jobs and scaling | [AI applications](docs/ai-applications.md) |
| MCP tools and programmatic execution | [MCP development](docs/mcp.md) |
| Agent context design and sources | [Agent workflow](docs/agent-workflow.md) |

Commands: `bin/doctor` (`--browser` for UI work), `bin/setup --skip-server`, `bin/dev`, `bin/rails test path:line`,
`bin/rails test:system`, `bin/format`, `bin/architecture`, `bin/ci`.
