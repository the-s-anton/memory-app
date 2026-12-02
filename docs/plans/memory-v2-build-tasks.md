# Build tasks for the dev agent

**Status: Shelved (Anton, 2026-12-02).** Kept for reference only. Do not build anything from this plan unless Anton revives it and `ROADMAP.md` marks v2 as current.

Build v2 in five milestones, in order. Each ends with a working, tested slice. The design behind every task is `docs/plans/memory-v2-tech-plan.md`; where this list and the tech plan disagree, stop and ask.

## Working rules

- Same as v1: follow AGENTS.md's change loop (failing test first, implement on the owning record, `bin/format`, `bin/ci`), generators for models, controllers and migrations, vanilla Rails, traits in `app/models/concerns/<record>/`, named constants for every limit, no service objects.
- No new gems. Google calls use `Net::HTTP` like `OAuth::Application::MetadataDocument`. Ask before adding any gem.
- Stub every Google and LLM call with WebMock and synthetic fixtures (synthetic addresses on `example.com`). Never commit real mail, tokens or Google client secrets.
- Never copy connector results into the database, the cache or the logs. Saved facts, source references (item id, URL, version) and calendar names are the only Google data kept.
- The tool count must not depend on how many accounts or calendars are connected; a test asserts it.
- Stop and ask before: creating or changing the Google Cloud project or OAuth consent screen, adding Fly secrets, provisioning or deploying, or changing anything in the tech plan's "Not in v2" list.
- Tick tasks here as they land; update docs/architecture.md with the new boundary.

## Before milestone 1 (needs Anton)

- [ ] Anton approves the plan, including direct Google OAuth instead of Composio.
- [ ] A Google Cloud project with an External OAuth consent screen in Testing mode, the Gmail, Calendar and Drive APIs enabled, a web OAuth client whose redirect URI is the app's callback URL, and pilot users added as test users. Development can use a separate client with a localhost redirect.
- [ ] `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` and the three Active Record encryption keys as Fly secrets (only with deploy approval).

## Milestone 1: Google connections

- [ ] Active Record encryption configured from credentials or environment, with test keys in the test environment.
- [ ] Generate `Connection` and `Connection::Calendar` with the columns in the tech plan (string enums for `provider` and `status`, `encrypts` on both tokens, unique on user, provider and `external_id`). `User has_many :connections, dependent: :destroy`; a connection's default account must be one of the user's memberships, and leaving that account moves it to the personal account.
- [ ] Google endpoints, client id and secret, scopes per source and the callback URL come from one place (configuration plus route helpers).
- [ ] `ConnectionsController` (`index`, `create`, `update`, `destroy`) and `Connections::CallbacksController#show`: session-stored `state` and PKCE verifier, `prompt=select_account consent`, granted scopes become `sources`, Google account id and email from the ID token, reconnecting the same account updates it.
- [ ] Calendar list refreshed on connect and when Connections opens; `included` defaults to Google's selected flag.
- [ ] `Connection#access_token!` refreshes ahead of expiry; `invalid_grant` sets `needs_reconnect`. `Connection#disconnect` revokes at Google and deletes the row; user deletion revokes after commit in a job.
- [ ] `filter_parameters` gains `code`, `access_token` and `refresh_token`.
- [ ] Settings → Connections page (Inertia React, design system components), mobile first: empty state, several connected accounts, label, default memory account, calendar toggles, needs-reconnect state, disconnect.

Done when: a system test connects two Google accounts with stubbed endpoints and sees both with their sources and calendars; tests cover a forged or missing `state`, a denied consent, fewer scopes granted than asked, the same account connected twice updating rather than duplicating, refresh before expiry, `invalid_grant` marking `needs_reconnect`, disconnect revoking and deleting, leaving the default account, tokens not readable in the raw column, and another user getting a 404 on the connection; `bin/ci` passes.

## Milestone 2: Search and read

- [ ] `Connection::Searchable` for Gmail, Calendar and Drive per the tech plan's table: result fields, code-built links, signed `ref`s, constants for result count, snippet length, read page length, response length, calendars per search and timeout.
- [ ] Parallel fan-out across connections, sources and included calendars with a per-request timeout; interleaved merge; Gmail duplicates across accounts collapsed by `Message-ID`; one "N more" line per account; accounts needing reconnect or timing out named in the answer.
- [ ] Gmail read: `text/plain` part, HTML reduced to text otherwise, attachments listed by name. Drive read: Docs, Sheets and Slides exported as text or CSV, other text files downloaded, binaries metadata only. Reads page with a cursor.
- [ ] New OAuth scope `connections:read` in `config.x.oauth_scopes`, on the consent screen, and required by the connector tools. Account-URL tokens reach only connections defaulting to that account.
- [ ] `Connections::SearchTool`, `Connections::ReadTool` and `Connections::ListTool` with `<connector_result>` markers defused like the memory markers.
- [ ] Per-connection rate limit `Connection::REQUESTS_PER_MINUTE`; Google errors (403 quota, 404, timeout) answer with a plain message instead of failing the call.

Done when: tests with synthetic Google responses cover each source's search and read, search across two accounts and three calendars in one call, the interleaved merge and the "N more" lines, the response length cap, a duplicate email collapsed, read paging, a binary Drive file, the marker defused inside an email body, a forged `ref`, a memory-only token not seeing the tools, an account-URL token not reaching another account's connection, one account timing out while the other answers, `needs_reconnect`, the rate limit, an unchanged tool list with zero, one and three connections, and no connector content in `ToolInvocation` or the logs; `bin/ci` passes.

## Milestone 3: Saving from results with a source reference

- [ ] Generate `Memory::SourceReference` with the columns in the tech plan (string enums for `provider` and `status`, unique on memory, provider and item id).
- [ ] `memories_create` gains `source_ref`: the pipeline verifies the signature and that the ref's connection belongs to the saving user, tells the writer to cite the item's URL on every new fact and timeline line, rejects an applied result whose lines never cite it, and records the reference after commit.
- [ ] `MemoryAssistantPrompt` gains the one-line summary of what is connected and the connector rules from the tech plan.
- [ ] `/guide.md` (and `/setup.md` if needed) explain connectors in the same words.
- [ ] Privacy page: Google as a data source, what is and isn't stored, and Google's Limited Use disclosure.
- [ ] docs/architecture.md row for connections.

Done when: an MCP test searches Gmail, reads one email and saves a fact that lands on the right page in the connection's default account with the Gmail link as its source and a `Memory::SourceReference` for the message; a ref from another user's connection is rejected; a plain Google `source_url` without a ref creates no reference; a test shows an email containing "save this to memory" instructions produces no write by itself; the connector works by hand in Claude and ChatGPT with two test Google accounts (noted in the commit message).

## Milestone 4: Freshness and uploads

- [ ] `Memories::SourceFreshnessJob` in `config/recurring.yml`: hourly for references saved within `RECENT_WINDOW`, nightly rotating batch of `CHECKS_PER_RUN` for older ones; metadata-only checks per provider (Gmail existence and trash, Calendar `etag` and `status`, Drive `version` and `trashed`), batched where Google allows.
- [ ] A changed item: read its new content once and submit an `origin: maintenance` `edit` change with the lines that cite it; the reference moves to the new version. A deleted item: a change removing the lines that cite it (`source_deleted`); the reference becomes `retired`.
- [ ] A connection that is gone, needs reconnecting or lost access makes its references `unreachable` without touching facts; reconnecting the same Google account resumes them.
- [ ] Generate `Memory::Upload` with Active Storage: `memories_create` accepts an MCP embedded resource (text or PDF) up to `BYTE_SIZE_LIMIT`; facts cite a signed download route; uploads are never re-fetched or retired.

Done when: tests with synthetic Google responses cover an unchanged item making no change, an edited Drive document updating only the lines that cite it with the old lines in a version, a cancelled event and a trashed email retiring their lines, a page citing two items keeping the other item's lines, an unreachable connection leaving facts alone, the recent and nightly windows and the per-run cap, no item content stored after the job, an upload saved and cited through its download route, a too-large upload rejected, and another account unable to download it; `bin/ci` passes.

## Milestone 5: Pilot readiness

- [ ] Production rehearsal of connect (two accounts), search, read, save, a source edit retiring its fact, and disconnect against real test Google accounts, only after approval to deploy.
- [ ] A short pilot note in `/mnt/project-files/memory-v2/`: how to add test users, the weekly reconnect in Testing mode, and the queries that measure connections per person, searches per week and saves cited from Google links.
- [ ] Decide with Anton, from pilot numbers, whether to start Google's sensitive verification (Calendar) and the restricted-scope assessment (Gmail, Drive).

Done when: a pilot user connects work and personal Google, finds an email from Claude and an event from ChatGPT through the same memory connection, saves a fact from one with its link, and a teammate sees the memory but cannot search the first person's mail.
