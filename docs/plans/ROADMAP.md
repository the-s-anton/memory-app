# Roadmap

The product: shared Markdown memory for people and teams. Claude, ChatGPT and other agents read and write it through one MCP connection per person that reaches all their accounts, and people read it in the web app. Memory stays accurate without anyone curating it by hand.

This file is the single source of truth for which plan is current, what happens next and what was decided. Where an older plan's text disagrees with a decision below, the decision wins. Project memory and chat threads point here; they don't keep their own copies.

## Versions

| Version | Plan files | Status |
| --- | --- | --- |
| v1: core memory | `memory-v1-tech-plan.md`, `memory-v1-build-tasks.md` | Current: built on main, running on the test app, waiting for the production deploy and pilot |
| v2: connectors | `archive/memory-v2-tech-plan.md`, `archive/memory-v2-build-tasks.md` | Shelved 2026-12-02 (Anton); reference only, build nothing from it |

To switch the current version, change the Status column; only Anton approves that change.

## Now: MVP production readiness

- v1 is on main and deployed to the test app (`memory-app-test` on Fly; `app.jolts.xyz` DNS points at it). Only the thread "Rebuild the dashboard on the design system's React components" deploys to it, one deploy at a time.
- Production waits on Anton's approval to provision and spend, plus his calls on the open items in the production plan: https://claude.ai/artifact/UNXBF8LDo42iUSXVSRcDJk (app name and region, error and uptime vendors, OpenAI production project with a hard budget, privacy and terms sign-off, login deletion for the pilot, daily limits).
- The runbook is `docs/deployment.md`; the last open v1 build task is the production rehearsal.

## Next

- Pilot with real teams. Pilot feedback decides what comes after; add items here only after real usage shows they are needed.

## How a new stage starts

1. A planning thread writes `memory-vN-tech-plan.md` and `memory-vN-build-tasks.md` in the v1 format, marks them "Draft, awaiting Anton's approval", updates this file and pushes to main.
2. Anton approves or changes the draft; the approval goes under Decisions and the version's Status becomes Current.
3. Builder and reviewer threads work through the build tasks, one milestone at a time.
4. A finished or abandoned plan moves to `archive/` with its status at the top.

## Decisions

Lasting product and architecture decisions, current state only, grouped by area. When a decision changes, edit its line (keep the dates) instead of adding a contradicting one.

### Workflow

- 2026-11-30: Changes are pushed straight to main; no pull requests, no hosted CI. Local `bin/ci` is the gate. Commits carry no AI attribution trailers. (Anton)

### Data and accounts

- 2026-11-30: UUIDv7 primary keys for every application table, generated in the app; library-owned Solid Queue/Cache/Cable tables keep bigint keys. Reason: account ids are part of permanent MCP connector URLs. (Anton)
- 2026-11-30: Sign-in is by magic link, not password. One flow covers sign-in and sign-up: an emailed one-time link (15 minutes) opens a confirm page, and confirming creates the user on first use. (Anton)
- 2026-12-02: Shared accounts stay; one login holds up to 6 verified addresses (Settings > Profile). Any of them signs in, invitations to any reach the login, and the primary gets our emails. An address is added only by opening its emailed link while signed in as the login that asked, within a day and in the same browser session; every add, removal, primary change and merge is emailed. An address that already has a login offers a merge (refused while both logins share an account). Later: join requests by company email domain. (Anton: "get it right from the start")
- 2026-12-02: Migrations were squashed into one `create_` migration per table before launch. After launch, migrations are append-only. (Anton)

### Memory, search and writes

- 2026-11-30: GBrain (github.com/garrytan/gbrain, MIT) and Perplexity's memory are reference designs: borrow ideas that fit, keep the MIT notice on copied code, note adopted ideas in the tech plan. (Anton)
- 2026-12-01: Retrieval must be clearly better than GBrain's, fast and scalable. Pages are embedded as ~150-word chunks with an HNSW index (pgvector 0.8 or later everywhere), ranked by their closest chunk, fused with a GIN-indexed keyword arm and a rare-word arm, then reranked by a model (`MEMORY_RERANK_MODEL`, fails open). Name typos, dated questions and "list every" questions are handled (name vocabulary, date words, `memories_index` filters). Every search change is measured with `test/evals/retrieval_eval.rb`. (Anton; 2026-12-02: close every gap where GBrain is ahead and lead on shared gaps)
- 2026-12-02: Model calls stay cheap without trading quality: the writer and merger stay on RubyLLM's default `gpt-6.1-sol` (live evals on 2026-12-02 showed `gpt-6.1-terra` scored the same on writes but wrote thinner merged summaries; revisit when save volume makes the price difference matter). Agents use explicit-only prompt caching with the instructions as the cached prefix, provider connections are kept alive, and query embeddings and reranker scores are cached. (Anton)
- 2026-12-02: Agents never edit pages directly. They state facts with `memories_save` and the writer decides; the writer returns only its changes for an existing page, so a save costs the same on a long page as on a new one. A statement whose subject can't be told is rejected with what's missing. (Anton)
- 2026-12-02: Skills: each account keeps versioned SKILL.md skills shared by its members and stored apart from memory pages. Assistants see one catalog line per skill, load one with `skills_get` and save with `skills_save`. No skills library of our own; skills come in by link (keeping `source_url` and `license`) or by the Copy prompt on the Skills page. (Anton)
- 2026-12-03: Skills have no length limit. The old 20,000-character cap followed the Agent Skills format's advice to keep a SKILL.md body near 5,000 tokens, because `skills_get` puts the whole skill in the agent's context. Now `skills_get` returns a long skill in parts of about 10,000 tokens (`cursor`), and only a 1,000,000-character guard against abuse remains. `search` also lists up to 3 matching skills beside its pages, by name, description or steps (keyword plus embedded ~150-word passages, no reranker), to open with `skills_get`; no new tool. No cap on the number of skills either: the instructions list the 50 most recently saved plus a line saying how many more search finds, and only a 1,000-skill guard against abuse remains. (Anton)

### MCP and assistants

- 2026-12-01: One MCP connection per person: `/mcp` reaches every account the person belongs to (or the accounts ticked at consent, editable in Settings > Assistants). Search and index span them with each page labelled; a save must name its account when there are several. Each account's own MCP URL still serves that account alone. (Anton)
- 2026-12-01: No in-app chat; people reach memory through MCP only. (Anton)
- 2026-12-02: The MCP server follows Anthropic, OpenAI and Stripe guidance: `search` and `fetch` in ChatGPT's shapes, a title and output schema on every tool, `isError` on rejections, a `hint` with the next step in every result, and opaque cursors for paging `search`, `memories_index` and `fetch`'s timeline. (Anton)
- 2026-12-02: Agents should use memory on every message. A Claude Code plugin we serve ourselves bundles the connector and a `UserPromptSubmit` hook with the memory rule; `/setup.md` installs the same hook for Codex; onboarding has a "Keep it on in every chat" step for chat apps. No transcript capture. (Anton)

### Web app

- 2026-12-01: The signed-in app is React 19 through Inertia Rails, built from Anton's design system's shadcn/ui components. Mobile first, single column for reading, plain form posts, pagy for lists, live updates from the account's stream. Public pages stay ERB. Counts come from counter caches, never COUNT queries on page views. (Anton)
- 2026-12-02: Memory is read-only on the web: only assistants write it. No new/edit pages, no restore, no per-page download; "Download all" lives in Settings > Data. History opens in a dialog showing only changed lines. (Anton)
- 2026-12-02: Navigation: one account menu (Notion-style), Settings in sections (Account, Members, Assistants, Data, Profile), one global ⌘K search, header holds page actions only, no account name in breadcrumbs. (Anton)
- 2026-12-02: Dashboard follows `docs/dashboard-principles.md` (Stripe practice): Home is full width with four 7-day numbers and sparklines, recent changes and recently updated pages; Analytics holds growth, use and accuracy proxies; colour only carries meaning; explanations sit behind info tips; no Maintenance page (upkeep shows in Activity). (Anton)
- 2026-12-02: Onboarding suits non-technical people: pick your assistant, follow that app's own steps, then paste a one-line starter prompt that points the assistant at `/setup.md`, which seeds the first pages and suggests skills. The page shows "Connected" live; the dashboard stays hidden until the account's first page (`accounts.onboarded_at`). (Anton)

### Brand, domain and email

- 2026-12-02: Nothing hard-coded: the brand is `config.x.product_name`, the host is `APP_HOST`, and a guard test refuses literal hosts or the brand word in `app/`. (Anton)
- 2026-12-02: The product domain is jolts.xyz, with the web app and MCP server at `app.jolts.xyz`. Until production exists it points at the test app, and `APP_HOST_ALIASES` keeps `memory-app-test.fly.dev` served. Email goes through the Twilio Email API from `noreply@jolts.xyz`, with SPF and DMARC `p=quarantine`. (Anton)
- 2026-12-02: The bare domain jolts.xyz is the one-page home page (`SITE_HOST`), in a glyph style with an original pixel critter, a hopping spark with a lightning tuft, that zaps loose notes into pages; `app.jolts.xyz` is sign-in and the dashboard, and its `/` goes to sign-in. Every other path on the bare domain moves to the app host. (Anton)
- 2026-12-03: The product brand is Jolts (`config.x.product_name`), everywhere: home page, dashboard, emails and the MCP server name. (Anton)
- 2026-12-04: The home page is a night library, dark in either theme: glyph bookshelves around an arched window onto the moon and twinkling stars, where the spark critter files notes. Chosen over a galaxy scene and the earlier valley. (Anton)
- 2026-12-04: Privacy and Terms are marketing pages: they live on the bare domain in the home page's layout (same header, footer, dark theme and type), and the app host moves them there. (Anton)
- 2026-12-04: Privacy Policy and Terms of Service are written to a professional standard (numbered sections with contents, legal bases, AI processing, retention, rights, liability cap of the greater of 12 months' fees or USD 100). LEGAL_OPERATOR, GOVERNING_LAW and SUPPORT_EMAIL fill in the operator, governing law and contact once set; they still need Anton's answers and a lawyer's review before relying on them. (Anton asked; not legal advice)
- 2026-12-02: Logo is "C3": an outlined base with two shorter lines above it, one stroke weight with square caps (Perplexity-like line style, not their mark), white on an off-black tile. `app/javascript/images/icon.svg` is the single source for the favicon set, app icons, plugin icon and in-page logo; the wordmark is the brand name set in Geist. (Anton)
- 2026-12-02: One connection reaches all of a person's accounts, so the starter prompt names no account (Anton: naming one was "off"). Each account has an optional one-sentence purpose (`accounts.purpose`, max 280; a personal account starts with `Account::PERSONAL_PURPOSE`, shared ones set it on the new-account form; changed only in Settings > Account, not onboarding; the person for their personal account, owners for shared ones). The MCP instructions list every reachable account with who reads it and its purpose, and a save without `account` is refused with the same list; /setup.md seeds each empty account by its purpose. (Anton, project thread)
- 2026-12-02: Onboarding has one prompt, as in GBrain ("Read <app>/setup.md and follow it to set up Memory"); the separate paste-into-settings step is gone. /setup.md does the rest per app: coding agents write the standing line and hook themselves, chat apps hand the person one plain line (no tool names or URLs) plus the exact settings link. (Anton, project thread)
