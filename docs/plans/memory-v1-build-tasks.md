# Build tasks for the dev agent

Build v1 in eight milestones, in order. Each milestone ends with a working, tested slice. The design behind every task is `docs/plans/memory-v1-tech-plan.md`; where this list and the tech plan disagree, stop and ask. Connectors are not part of v1.

**Status (2026-12-02):** milestones 0 to 7 are done; only the production rehearsal is open. Later decisions are in `ROADMAP.md` and win over this list.

## Working rules

- Follow the repo's AGENTS.md change loop: read docs/architecture.md first; for each behaviour change write the smallest failing test, run it, implement on the owning record, run the focused test, then `bin/format` and `bin/ci`.
- Create models, controllers, jobs and migrations with `bin/rails generate`; add gems with `bundle add` and commit Gemfile.lock. Gems for v1: `pg_search`, `neighbor`, `commonmarker`, `doorkeeper`, `mcp`. Ask before adding any other.
- Vanilla Rails as the repo describes: CRUD through the parent's association, state changes as verbs on the record, non-CRUD verbs as sub-resource controllers, traits in `app/models/concerns/<record>/`, string enums with frozen mappings, named constants for every limit and threshold, no service objects.
- Keep this file and the tech plan in `docs/plans/`; tick tasks here as they land; update docs/architecture.md when a new boundary appears.
- Stop and ask before: provisioning or deploying anything, changing Fly settings (including enabling database extensions), resetting migrations, or changing anything in the tech plan's "Not in v1" list.
- Stub every external HTTP call (LLM provider included) with WebMock and synthetic fixtures. Never commit credentials or real personal data.

## Milestone 0: Accounts and sign-in

- [x] Decide the primary-key type (UUID or bigint): UUIDv7, see ROADMAP Decisions before the first application migration. Switching the starter's unreleased RubyLLM migrations to UUID needs explicit approval (docs/code-style.md).
- [x] Run `bin/rename` with the product name (`memory_app`: a `Memory` application module would clash with the `Memory` model).
- [x] `bin/rails generate authentication`, then passwords replaced by magic links (Anton, 2026-11-30): `MagicLink` emails a one-time link, a confirm page posts it to `SessionsController#create`, which finds or creates the user.
- [x] Generate `Account` (`name`, `personal` boolean) and `Membership` (`account`, `user`, `role` string enum `owner`/`member`, unique on account and user).
- [x] Sign-up creates the user, a personal account and an owner membership in one transaction.
- [x] URL-scoped accounts: routes under `/accounts/:account_id`, and an `AccountScoped` controller concern that sets `Current.account` and `Current.membership` through the signed-in user's memberships (404 otherwise).
- [x] Create an additional account (the creator becomes owner); account switcher in the header listing the user's memberships.
- [x] One migration enabling `vector`, `pg_trgm` and `unaccent` (the Fly database toggles themselves need approval).

Done when: sign-up, sign-in (both by magic link), creating a second account and switching work in a system test; a member of one account gets a 404 on another account's pages (integration test); `bin/ci` passes.

## Milestone 1: Memory pages and links

- [x] `bundle add neighbor commonmarker`. Generate `Memory` with the columns in the tech plan's data model: string enums for `kind` and `status` (`active`, `archived`), unique index on account and slug, HNSW index on `embedding`, trigram GIN index on `title`.
- [x] `Memory::Markdown`: parse frontmatter into `title`, `kind`, `aliases`; set `slug` on create; derive `summary` (first sentence, 160 characters) and `content_digest` on every save.
- [x] Generate `Memory::Link`; `Memory::Linkable` parses `- relation [[slug]]` lines (`works_at`, `part_of`, `related_to`, `supersedes`) and inline `[[slug]]` as `mentions`, and rebuilds the memory's parsed links in one transaction. The relation list is a constant on `Memory::Link`.
- [x] Generate `Memory::Version` (with `change_id`); `Memory::Versionable` writes a snapshot of the previous state before every change. `Memories::VersionsController#index` and `#show` list versions with reasons and a diff; `Memories::RestorationsController#create` restores through the write pipeline (milestone 3), so a restore is itself versioned.
- [x] `Memory::Embeddable` with `Memories::EmbedJob` after commit. Confirm `RubyLLM.embed`'s result accessor in the installed 2.2.0 gem first.
- [x] Pages: memory list, page view (rendered Markdown, links, backlinks, unresolved links) and history. Until milestone 3, the web editor saves directly; after it, every save goes through the pipeline.

Done when: tests cover frontmatter parsing, slug stability on rename, all five relation types, unknown slugs, link rebuild on edit, a version written on each kind of change, restore keeping full history, and embedding enqueued on change (provider stubbed).

Built (2026-11-30): the account root is the memory list. Links keep `target_slug` so an unknown `[[slug]]` is an unresolved link until that page exists, then resolves on create. Versions have no reason column; the history shows reasons from `Memory::Change` once milestone 3 adds it, and `memory_versions.change_id` gets its foreign key then. Until milestone 3, the editor and restore save directly (still versioned).

## Milestone 2: Search

- [x] `bundle add pg_search`. `Memory::Searchable`: one `pg_search_scope` against title (A), aliases (B) and body (C) using `tsearch` (English dictionary, prefix) plus `trigram` on title, ignoring accents.
- [x] Semantic search with `nearest_neighbors(:embedding, ..., distance: "cosine")` on the query embedding.
- [x] Reciprocal-rank fusion of the two top-20 lists; exact slug or alias match first; top 10 with snippet, match type and one hop of links; keyword-only fallback if embedding fails. All limits are constants.
- [x] `Memory.index_for(account)`: active pages as `slug · kind · title · summary`, most recently updated first, capped by a constant (300).
- [x] Search box and index view on the memory list.

Done when: tests with synthetic embeddings show a keyword-only hit (an invoice number), a semantic-only hit (a paraphrase), fusion order, exact-match priority, the fallback, the index format and cap, and no results from another account.

## Milestone 3: Write pipeline

- [x] Generate `Memory::Change` with the columns in the data model (string enums for `origin`, `kind`, `status`).
- [x] `Memory::Change::Validatable`: allowed frontmatter keys, known kind and relations, a source on every Facts and Timeline line (`http`/`https` link or `[Source: ...]` note), size limit, and secret patterns (API keys, passwords, card numbers). Each failure rejects with the rule's name.
- [x] Subject lookup: exact slug, title or alias, then the top three hybrid search results.
- [x] `bin/rails generate ruby_llm:schema MemoryChangeSchema` (`decision`: create, append, edit or reject; `target_slug`; `markdown`; `reason`; `confidence`) and a `MemoryWriterAgent` with instructions in `app/prompts/memory_writer_agent/instructions.txt.erb`. Re-validate the returned Markdown; invalid output rejects.
- [x] `change.apply`: one short transaction (no network inside it) that snapshots a version, writes the page, rebuilds links and derived fields; embedding after commit. Archive superseded decision notes instead of deleting.
- [x] Run inline with a 20-second budget for MCP and chat calls; on timeout or provider outage leave the change `pending` and let `Memories::ChangeJob` finish it. The web editor and restores submit changes too.
- [x] History view shows each change's origin, decision and reason.

Done when: tests (provider stubbed) cover each validation rule, a new fact landing on an existing page through an alias, create, append, an edit after a contradiction with the old text kept in a version, a superseded note archived, a rejection returning its reason with memory unchanged, invalid model output rejected, and the pending fallback finishing in the job.

## Milestone 4: MCP server

- [x] `bundle add doorkeeper mcp`. Doorkeeper with authorization code and PKCE (S256) required; resource owner = membership; scopes `memory:read`, `memory:write`; consent screen names the account.
- [x] `OAuth::RegistrationsController` (Dynamic Client Registration) and support for client ID metadata documents; `/.well-known/oauth-authorization-server` and protected-resource metadata for each account's MCP URL; check Doorkeeper's own metadata route doesn't shadow ours.
- [x] `Accounts::McpController#create` at `/accounts/:account_id/mcp`, passing requests to the `mcp` server in stateless mode; rejects tokens whose membership belongs to another account; `rate_limit` here and on registration.
- [x] `ApplicationTool` deriving public names from class names. `Memories::IndexTool` (index without a query, hybrid search with one), `Memories::GetTool`, `Memories::CreateTool` (submits a `Memory::Change` and returns applied or rejected with the reason).
- [x] Publish the index as the MCP resource `memory://index` and the assistant prompt from the tech plan as an MCP prompt.
- [x] Generate `ToolInvocation`; record every tool call.

Done when: tests cover registration, discovery documents, cross-account token rejection, missing scope, and each tool's output shape; the connector works by hand in Claude, ChatGPT and Claude Code (results noted in the pull request).

## Milestone 5: In-app chat

- [x] Add `account`, `membership` and `reply_error` to chats; no content presence validation on `Message`.
- [x] Turn on RubyLLM message broadcasting; chat page with `turbo_stream_from @chat` and one partial per role.
- [x] `bin/rails generate ruby_llm:agent MemoryAgent` with `app/prompts/memory_agent/instructions.txt.erb`; tools under `app/tools/memory_agent/` for index and search, get, and create, calling the same model methods as the MCP tools.
- [x] `Chats::MessagesController#create` calls `chat.ask_later`; `Chats::ReplyJob` completes through `MemoryAgent` with broadcasting, keeps the retry policy, adds `discard_on RubyLLM::BadRequestError`, and records `reply_error`.

Done when: a synthetic-provider test covers one tool round trip and a retried reply without duplicated input; a system test shows a streamed answer.

## Milestone 6: Nightly maintenance

- [x] `bin/rails generate ruby_llm:schema MemoryMergeSchema` (`same_subject`, `confidence`, `merged_markdown`, `reason`).
- [x] `Memories::MaintenanceJob` in `config/recurring.yml`. All fixes are `Memory::Change` rows with `origin: maintenance`, so they are validated and versioned.
- [x] Exact duplicates (same digest, title or alias in the same account and kind) merge into the older page.
- [x] Likely duplicates: for pages changed since the last run, five nearest neighbours in the same kind, one schema call per pair. Merge when confident; for `person` and `company` pages also require a shared identifier (email, domain or profile URL in aliases or sources). Otherwise add a `related_to` link. Remember decided pairs so they aren't re-checked.
- [x] A merge keeps both bodies in versions, unions aliases, repoints links, and archives the duplicate with `merged_into_id`.
- [x] Link repair: unresolved `[[slugs]]` that now exist resolve; links to archived pages point to their replacement.

Done when: tests cover exact duplicates merging, two same-name people without a shared identifier staying separate and linked, a shared email merging them, link repointing, versions for both pages, decided pairs skipped next run, and invalid model output making no change.

## Milestone 7: Pilot readiness

- [x] Invitations: generate `Account::Invitation`; owners invite by email to non-personal accounts; the one-time link creates a `member` membership after sign-in or sign-up.
- [x] Download one memory, or all of an account's memories, as `.md` files.
- [x] Privacy page listing what is stored and the subprocessors (LLM provider, Fly).
- [ ] Production rehearsal per docs/deployment.md, only after approval to provision and deploy.

Done when: a second person invited to a work account can search and add memories there, use it from Claude through that account's connector, and sees nothing from the inviter's personal account.
