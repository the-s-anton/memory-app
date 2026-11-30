# MCP development

Reviewed 2026-11-13. This is implementation guidance, not a claim that the starter
exposes an MCP server. Add a server only with an application identity and permission
model. Use the [official Ruby SDK](https://github.com/modelcontextprotocol/ruby-sdk)
and its current Rails/transport documentation; do not assume a similarly named
third-party Rails gem is the official integration. Add justified dependencies with
`bundle add`, and generate application framework files with Rails generators.

## One application, explicit boundaries

Keep HTTP tools in the Rails application when they use the same records and rules.
A dedicated configured hostname can isolate routing, tokens and observability;
it does not require a microservice or duplicate business logic. Build URLs with
Rails helpers and deployment configuration. Production remote endpoints use HTTPS.
Local Rails defaults can remain unchanged.

An authenticated connection represents its principal and granted scopes. Each call
must authorize the requested workspace and record through current membership.
Never trust a model-supplied account ID, a remembered browser selection or an
unguessable public ID as authorization. Keep application integration credentials
separate from user-level agent connections, and support revocation independently.

Remote HTTP authorization must validate issuer, audience/resource, expiry and scopes.
Never pass through an unrelated upstream access token. Protect OAuth redirects,
metadata discovery and outbound fetches from SSRF; check allowed hosts/origins at
transport boundaries. Stdio uses local process permissions rather than browser
OAuth, but still needs constrained credentials and trusted executable paths.
Follow [MCP security guidance](https://modelcontextprotocol.io/specification/latest/basic/security_best_practices).

## Tool organization and contracts

Organize tools by resource: `app/tools/accounts/get_tool.rb` with
`Accounts::GetTool`, then `CreateTool`, `UpdateTool`, `DestroyTool` as needed.
Use explicit stable protocol names such as `accounts_get`; these are our naming
conventions, not a protocol requirement. For a genuine action, expose its resource
(e.g. a closure) instead of an arbitrary catch-all command tool.

Each tool needs a precise purpose, input schema, bounded output schema, permission
requirements and meaningful error behavior. Return only useful fields, public
identifiers and route-generated links. Lists require limits, stable ordering and
pagination. Report invalid input and forbidden operations without exposing hidden
records or provider internals. Tool annotations describe read-only/destructive/
idempotent behavior; they never enforce permissions.

Keep tools thin: authorize, translate typed input, invoke the owning model and
serialize the permitted result. Do not copy controller business logic. Evaluate
tools on realistic tasks and common mistakes; clear descriptions and compact
results help more than hundreds of vaguely distinguished tools.
See [Anthropic's tool design guidance](https://www.anthropic.com/research/writing-tools-for-agents).

Resources provide bounded reference data. Prompts provide reusable, user-invoked
workflows. Neither is a hidden authorization mechanism. Publish agent instructions
through a stable route with Markdown content negotiation where useful; describe
setup, permissions, discovery, errors and verification. Keep sensitive tokens out
of prompts, URLs and examples. Negotiate client capabilities rather than assuming
every host supports every resource, prompt or approval feature.

## Direct calls, discovery and programmatic execution

Choose the smallest execution path that improves measured task success:

| Workload | Starting point |
| --- | --- |
| A few reads or one explicit change | Direct, tightly scoped tools |
| Large tool catalog | Discover a relevant subset before loading schemas |
| Repeated queries, joins, filtering or aggregation | Sandboxed programmatic orchestration |
| High-impact write | Explicit approval bound to concrete action and arguments |

Programmatic execution can keep intermediate rows outside the model context and
return only a useful result. It adds a sandbox and a tool bridge to operate, so it
is not automatically the primary path for every CRUD operation. Measure total billed
tokens, errors, latency and operational cost against direct calls on the same tasks.
See [Anthropic's MCP code-execution research](https://www.anthropic.com/research/code-execution-with-mcp).

Do not confuse three different integrations:

1. A model directly calls MCP tools through its provider's connector.
2. A sandboxed program calls an MCP client bridge and returns selected results.
3. A provider's native programmatic tool-calling feature invokes supported custom
   tools from its code-execution environment.

As reviewed, Anthropic's native programmatic calling does **not** support tools
supplied by its MCP connector. A sandboxed MCP client bridge is a separate design.
Check model support and `allowed_callers` in the
[provider documentation](https://platform.claude.com/docs/en/agents-and-tools/tool-use/programmatic-tool-calling).
Do not infer cross-provider support from matching feature names.

OpenAI's Responses MCP integration supports tool filtering and approval requests.
Handle approval for the particular tool call and arguments; do not globally disable
it for sensitive operations. Treat server results as untrusted input. Separate
public web research from private-data access to reduce exfiltration through queries.
See [OpenAI's MCP guidance](https://developers.openai.com/api/docs/guides/tools-connectors-mcp).

RubyLLM has [MCP client support](https://rubyllm.com/mcp/),
[tool search](https://rubyllm.com/tool-search/) and
[code execution](https://rubyllm.com/code-execution/). Verify compatibility against
the locked gem before choosing a bridge. Its code execution requires a configured
sandbox and additional runtime support; this starter does not install that runtime
or enable an unrestricted execution tool.

## Sandbox and approval boundary

Never evaluate generated code inside the Rails web or job process. A sandbox must
have explicit CPU, memory, elapsed-time, process, filesystem and network limits.
Expose only authorized tool methods, not Rails models, arbitrary SQL or shell access.
Avoid mounting application secrets or production credentials. Enforce authorization
at every bridge call even after the model has selected a tool. Limit tool output,
iteration count and concurrency; cancellation must terminate outstanding work.

Treat generated code, downloaded files, remote descriptions and tool results as
untrusted. A read tool can still disclose data through a later outbound request.
Approvals must show a concrete destination and effect, expire appropriately and
be checked again when executing. Retries need operation-level idempotency; a
sandbox restart does not prove a prior write failed.

## Audit and verification

Record actor, authorized account, client, protocol/tool version, request correlation,
start/end time, result status and approval decision. Reuse the owning operation's
record where it represents the same lifecycle. If an MCP invocation has a distinct
lifecycle, generate one namespaced usage model; do not invent a hierarchy of log
models. Store minimized arguments/results only when policy permits. Redact secrets
before persistence, and distinguish model inference usage from MCP invocations.

Test initialization/discovery, schema errors, pagination, read/write permissions,
cross-account access, revoked connections, approval replay, retry idempotency and
bounded output. Exercise the actual supported client and transport before claiming
setup works. Test local fixtures in CI, then a controlled provider/client smoke test
with no secret output. Keep those evidence levels separate.
