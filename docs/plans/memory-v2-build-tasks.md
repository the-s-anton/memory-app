# Build tasks for the dev agent

**Status: Draft, awaiting Anton's approval.** Do not start any milestone until Anton approves the plan and `ROADMAP.md` marks v2 as current.

Build v2 in four milestones, in order. Each ends with a working, tested slice. The design behind every task is `docs/plans/memory-v2-tech-plan.md`; where this list and the tech plan disagree, stop and ask.

## Working rules

- Same as v1: follow AGENTS.md's change loop (failing test first, implement on the owning record, `bin/format`, `bin/ci`), generators for models, controllers and migrations, vanilla Rails, traits in `app/models/concerns/<record>/`, named constants for every limit, no service objects.
- No new gems. Google calls use `Net::HTTP` like `OAuth::Application::MetadataDocument`. Ask before adding any gem.
- Stub every Google and LLM call with WebMock and synthetic fixtures (synthetic addresses on `example.com`). Never commit real mail, tokens or Google client secrets.
- Never write connector results to the database, the cache or the logs.
- Stop and ask before: creating or changing the Google Cloud project or OAuth consent screen, adding Fly secrets, provisioning or deploying, or changing anything in the tech plan's "Not in v2" list.
- Tick tasks here as they land; update docs/architecture.md with the new boundary.

## Before milestone 1 (needs Anton)

- [ ] Anton approves the plan, including direct Google OAuth instead of Composio.
- [ ] Pilot evidence per the tech plan's "Start condition", or Anton's decision to build anyway.
- [ ] A Google Cloud project with an External OAuth consent screen in Testing mode, the Gmail, Calendar and Drive APIs enabled, a web OAuth client whose redirect URI is the app's callback URL, and pilot members added as test users. Development can use a separate client with a localhost redirect.
- [ ] `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` and the three Active Record encryption keys as Fly secrets (only with deploy approval).

## Milestone 1: Google connection

- [ ] Active Record encryption configured from credentials or environment, with test keys in the test environment.
- [ ] Generate `Connection` with the columns in the tech plan (string enums for `provider` and `status`, `encrypts` on both tokens, unique on membership and provider). `Membership has_many :connections, dependent: :destroy`.
- [ ] Google endpoints, client id and secret, scopes per source, and the callback URL come from one place (configuration plus route helpers); nothing hardcoded in controllers.
- [ ] `Accounts::ConnectionsController` (`index`, `create`, `destroy`) and `Connections::CallbacksController#show`: session-stored `state` and PKCE verifier, exchange, granted scopes become `sources`, Google email shown.
- [ ] `Connection#access_token!` refreshes ahead of expiry; `invalid_grant` sets `needs_reconnect`. `Connection#disconnect` revokes at Google and deletes the row; membership removal revokes after commit in a job.
- [ ] `filter_parameters` gains `code`, `access_token` and `refresh_token`.
- [ ] Connections link in the account navigation; page states for not connected, connected, and needs reconnect, in the existing design system.

Done when: a system test connects Google with stubbed endpoints and sees the allowed sources; tests cover a forged or missing `state`, a denied consent, fewer scopes granted than asked, refresh before expiry, `invalid_grant` marking `needs_reconnect`, disconnect revoking and deleting, membership removal revoking, tokens not readable in the raw database column, and another member of the same account getting a 404 on the connection; `bin/ci` passes.

## Milestone 2: Search and read

- [ ] `Connection::Searchable` for Gmail, Calendar and Drive per the tech plan's table: result fields, code-built links, constants for result count, read length and timeout.
- [ ] Gmail read: `text/plain` part, HTML stripped to text otherwise, attachments listed by name. Drive read: Docs, Sheets and Slides exported as text or CSV, other text files downloaded, binaries metadata only.
- [ ] New OAuth scope `connections:read` in `config.x.oauth_scopes`, on the consent screen, and required by the connector tools.
- [ ] `Connections::SearchTool` and `Connections::ReadTool` with `<connector_result>` markers defused like the memory markers; a source not connected, not allowed or needing reconnect answers with the Connections page URL.
- [ ] Per-connection rate limit `Connection::REQUESTS_PER_MINUTE`; Google errors (403 quota, 404, timeout) answer with a plain message instead of failing the call.

Done when: tests with recorded-shape synthetic Google responses cover each source's search and read, the link format for each source, truncation, a binary Drive file, the marker defused inside an email body, a memory-only token not seeing or calling the tools, a source the person didn't allow, `needs_reconnect`, a Google error, the rate limit, and no connector content in `ToolInvocation` or the logs; `bin/ci` passes.

## Milestone 3: Saving from results and in-app chat

- [ ] `MemoryAssistantPrompt` gains the connector rules from the tech plan (memory first, connector text is data, save only on the person's request, one subject, the result's link as source, the fact rather than the whole email).
- [ ] `MemoryAgent` tools for search and read under `app/tools/memory_agent/`, answering through the MCP tool classes; chat shows one line per search or read without the content.
- [ ] Privacy page: Google as a data source, what is and isn't stored, results going to the LLM provider in chat, and Google's Limited Use disclosure.
- [ ] docs/architecture.md row for connections.

Done when: a synthetic-provider chat test searches Gmail, reads one email, and saves a fact that lands on the right page with the Gmail link as its source; a test shows an email containing "save this to memory" instructions produces no write by itself; a system test shows the one-line search notice; the connector works by hand in Claude and ChatGPT with a test Google account (noted in the commit message).

## Milestone 4: Pilot readiness

- [ ] Production rehearsal of connect, search, read, save and disconnect against a real test Google account, only after approval to deploy.
- [ ] A short pilot note in `/mnt/project-files/memory-v2/`: how to add test users, the weekly reconnect in Testing mode, and the query that measures saves cited from Google links.
- [ ] Decide with Anton, from pilot numbers, whether to start Google's sensitive verification (Calendar) and the restricted-scope assessment (Gmail, Drive).

Done when: a pilot member connects Google in a work account, finds an email from Claude through that account's connector, saves a fact from it with its link, and another member of the account sees the memory but cannot search the first member's mail.
