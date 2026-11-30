# Agent-first Rails starter

Status: implemented; hosted execution blocked. Date: 2026-11-13. Owner: engineering.

## Outcome

Provide a reusable Rails foundation with generic engineering guidelines, repository
workflows, durable AI persistence, and practical MCP development guidance. No product
identity, customer data, application-specific account schema or proprietary product
contracts should be copied into this starter.

## Scope and acceptance

- Inventory every source guideline, skill and enforcement script; map reusable rules
  to destination documents. Retain starter-specific setup and ownership truth.
- Validate AI and agent-development recommendations against OpenAI and Anthropic
  primary sources, RubyLLM's current documentation and installed gem APIs.
- Cover persisted chats, messages, tool calls/results, usage, jobs, model selection
  and refresh, retries, cancellation, concurrency, privacy and authorization.
- Explain direct tools, discovery and programmatic execution separately. Prefer
  programmatic orchestration for measured multi-step/data-heavy workloads; do not
  expose unrestricted eval or claim universal token savings.
- Include MCP server/client boundaries, schemas, resource naming, prompts, OAuth,
  auditing, consent, token scope and tenant isolation.
- Keep the starter runnable without provider secrets; tests must use synthetic
  provider fixtures. Verify persistence across a tool-calling round trip.
- Keep Bullet in development/test, logging without browser alerts and raising on
  exercised test findings. Add dependencies only for implemented behavior.
- Run formatting, CI, a fresh-database setup and relevant browser checks; publish
  the reviewed candidate to the requested repository and inspect hosted checks.
- State explicitly that 1,000 simultaneous agents requires a workload benchmark,
  provider quotas and capacity planning; configuration is not performance evidence.

## Current evidence

Target starts at 931397b with clean working tree, Solid Queue 1.7.0, Rails 8.1,
Bullet already installed, six repository skills and documentation/architecture
checks. RubyLLM 2.2.0 is now installed through its official generator. No business schema or authentication exists.
The source has newer trait-concern locations, string enum guidance, public-ID
rules, MCP tool naming, frontend/interface separation and agent workflows.

RubyLLM online docs now describe 2.2 APIs and vendor-owned support tables. Do not
copy an older application's acts_as/model APIs without checking installed source.
Sources reviewed so far:

- https://rubyllm.com/rails/
- https://rubyllm.com/agents/
- https://rubyllm.com/rails-persistence/
- https://rubyllm.com/rails-generators/
- https://rubyllm.com/durable-agents/
- https://rubyllm.com/async/
- https://rubyllm.com/code-execution/
- https://www.anthropic.com/research/code-execution-with-mcp
- https://www.anthropic.com/research/writing-tools-for-agents
- https://openai.com/index/harness-engineering/
- https://developers.openai.com/api/docs/guides/tools-connectors-mcp
- https://modelcontextprotocol.io/specification/latest/basic/security_best_practices
- https://github.com/modelcontextprotocol/ruby-sdk

The AI and MCP guides now cover persistence, durable execution, provider
programmatic-tool constraints, prompt conventions, privacy and evaluations.
Source recommendations are evidence, not universal application requirements.

## Delivery slices

1. Audit and port generic documents and six skills. Create a migration coverage map.
   Keep product interface/content plans out; extract reusable design principles.
2. Add focused AI and MCP guides with cited, dated compatibility notes. Reconcile
   all examples against the installed RubyLLM version before presenting them as runnable.
3. Install RubyLLM using bundle add and its official generator, refine minimal
   persistence and worker setup, add a deterministic persisted tool-roundtrip test.
   Do not add an unauthenticated chat UI or exposed MCP endpoint to a starter
   without an identity model.
4. Verify Bullet's nonvisual behavior, portable naming and documented commands.
   Run format/CI and inspect the complete diff, then publish and verify GitHub.

## Decisions and tradeoffs

Use conventional Rails jobs first; fiber concurrency is opt-in and must use
fiber-isolated Rails state, cooperative IO and measured connection pools. Do not
hold a DB transaction during remote inference. Bound in-flight work separately
from provider RPM/TPM limits. Retain serialized execution per conversation.

Keep protocol support documented without fabricating tenant authorization. A
public MCP server needs application-specific auth before it can be enabled.
Code execution requires an isolated runtime and least-privilege tool bridge;
ordinary CRUD remains direct when orchestration adds no value.

## Next action

After the repository owner resolves the GitHub Actions billing/spending block,
rerun verify and image for the published main revision.

## Verification

- Focused persistence/retry tests: 2 tests, 10 assertions, no failures. The original
  empty reply job failed to produce an assistant reply before implementation.
- Fresh disposable database: `bin/setup --skip-server` passed, including the
  vendor migrations and packaged model registry; no provider credentials required.
- `bin/format`, documentation links and `bin/ci` passed. CI ran 15 application tests
  (73 assertions), two browser tests (9 assertions), audits and production assets.
- Dependency audit initially found existing vulnerabilities. Rails 8.1.4.1,
  Nokogiri 1.19.7, Loofah 2.25.3, rails-html-sanitizer 1.7.2 and Addressable 2.9.2
  resolve the reported findings; the subsequent audit passed.
- Headless Chrome at verified 1400px and 390px: disclosure and reload work,
  stylesheet present, no page overflow or severe console errors; screenshots
  inspected. The code block scrolls within its own mobile region.
- Bullet is enabled in development/test with alerts, console output, footer and
  HTML injection disabled; its exception notifier is enabled only in test.
- Self-review covered runtime ownership, generated schema, retry behavior,
  dependency changes, document portability and explicit evidence boundaries.
- Candidate [GitHub run](https://github.com/the-s-anton/rails-starter/actions/runs/43472328557)
  could not start either verify or image: GitHub reports failed account payments or
  an insufficient spending limit. No code step ran. Publication is authorized;
  the local checks do not substitute for hosted/image acceptance.
- No live provider request, sandbox rehearsal, 1,000-agent load test or deployment
  has been performed.
