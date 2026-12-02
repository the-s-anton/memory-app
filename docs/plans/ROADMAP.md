# Roadmap

The product: shared Markdown memory for people and teams. Claude, ChatGPT and other agents read and write it through one MCP connection per person that reaches all their accounts, and people use it through the web app. Memory stays accurate without anyone curating it by hand.

This file says what is being built now, what comes next, and what was decided. Each plan in this folder is one stage of the product. A plan has a tech plan (the design) and build tasks (milestones with "Done when").

## Versions

Every version of the product lives in this one repository and one Claude project. This table is the only place that says which version is current; other docs and the project instructions point here.

| Version | Plan files | Status |
| --- | --- | --- |
| v1: core memory | `memory-v1-tech-plan.md`, `memory-v1-build-tasks.md` | Current: built on main, waiting for the production deploy and pilot |
| v2: connectors | `memory-v2-tech-plan.md`, `memory-v2-build-tasks.md` | Draft, awaiting Anton's approval; build only after approval and pilot evidence |

To work on a version, read its two plan files. To switch the current version, change the Status column; only Anton approves that change.

## Now

- **v1: core memory.** `memory-v1-tech-plan.md`, `memory-v1-build-tasks.md`. This covers accounts and members, memory pages with typed links and versions, keyword plus semantic search, the automated write pipeline, nightly maintenance, in-app chat and the MCP server. All eight milestones are on main (2026-12-01). Left: the production rehearsal and deploy, which wait on Anton's approval, accounts and secrets, then the pilot.

## Next

- **v2: connectors (drafted 2026-12-01, awaiting approval).** `memory-v2-tech-plan.md`, `memory-v2-build-tasks.md`. A member connects their own Google account (Gmail, Calendar, Drive, read-only) inside one memory account; assistants search and read it on demand with that person's token; nothing is stored; only what the person saves becomes memory. The plan recommends starting only once the pilot shows people need it beyond their assistant's built-in connectors, and calling Google directly instead of through Composio.
- Pilot feedback decides the rest. Add items here only after real usage shows they are needed.

## How a new stage starts

1. A planning thread writes `memory-vN-tech-plan.md` and `memory-vN-build-tasks.md` in the v1 format, marks them "Draft, awaiting Anton's approval", updates this file and pushes to main.
2. Anton reviews the draft and approves or changes it; approval is recorded under Decisions and the version's Status becomes Current.
3. Builder and reviewer threads then work through the new build tasks the same way as v1.

## Decisions

Record lasting product and architecture decisions here as one dated line each, with a link to the pull request.

- 2026-11-30: UUIDv7 primary keys for every table, generated in the app. The starter's unreleased RubyLLM, chat, message and Active Storage migrations are converted to uuid before the first deploy. Reason: account ids are part of permanent MCP connector URLs, and switching key types later is costly. (decided in the project thread)
- 2026-11-30: Changes are pushed straight to main; no pull requests. (decided in the project thread)
- 2026-11-30: Sign-in is by magic link, not password. One flow covers sign-in and sign-up: an emailed one-time link (15 minutes) opens a confirm page, and confirming creates the user on first use. Library-owned Solid Queue/Cache/Cable tables keep their bigint keys. (decided in the project thread)
- 2026-11-30: GBrain (github.com/garrytan/gbrain, MIT) and Perplexity's memory are reference designs: borrow ideas that fit the plan's scope and principles, keep the MIT notice on any copied code, and note adopted ideas in the tech plan. (decided in the project thread)
- 2026-12-01: Retrieval must be as good as or better than GBrain's, and scale. Search now embeds pages as ~150-word chunks (`memory_chunks`, re-embedded only where the text changed, in batched requests) and ranks a page by its closest chunk, adds a rare-word keyword list for question-style queries, and reranks the top 20 candidates with a model (`MEMORY_RERANK_MODEL`, default `gpt-6-luna` with reasoning off, fails open to the fused order). Chunk vectors have an HNSW index from the start; this needs pgvector 0.8 or later in every environment. Search must be fast (Anton, 2026-12-01): keyword lists read a stored, GIN-indexed tsvector (lifted from "Not in v1") and only the searched account's rows; the `pg_search` gem was removed because its ranking subquery scanned every account. Every search change is measured with `test/evals/retrieval_eval.rb`; results are in the v1 tech plan's Search section. (decided in the project thread)
- 2026-12-01: The web app gets a user dashboard (overview with stats, a 30-day change chart, recent changes and the connector URL; Activity with every applied or rejected change and its reason and source; Maintenance with merges and look-alike decisions; sources and merge notices on pages) in Anton's Web Design System (shadcn/ui, Neutral). The design system is ported as Tailwind tokens and ERB component classes; the app stays Hotwire/ERB and does not add React. (requested in the project thread)
- 2026-12-01: One MCP connection per person instead of one per account. `/mcp` reaches every account the person belongs to: the index and search span all of them with each page labelled by account, and a save must name its account whenever there are several (nothing is saved otherwise), so personal and team facts never cross silently. OAuth tokens now belong to the user; each account's own MCP URL still works for a one-account connector. This relaxes the v1 principle "Accounts are the boundary" for reading through MCP only. (decided in the project thread)
- 2026-12-01: The in-app chat (v1 milestone 5) is removed: people reach memory through MCP only. Its pages, models, jobs and tables are gone; `chat` stays as a historical Memory::Change origin. (Anton, project thread)
- 2026-12-01: The web app uses plain links and form posts (Turbo Drive and form handling off), pagy for lists, and live updates: every account page subscribes to its account's stream and morphs in place when a change commits or maintenance runs, keeping edited form fields. (Anton, project thread)
- 2026-12-01: Onboarding is one "Copy prompt": people paste it into Claude, ChatGPT or a coding agent, and it links to public Markdown pages (`/setup.md` to add the connector, keep standing instructions and verify a save; `/guide.md` for when to search, what to save and how to cite) instead of anything users install. The homepage, Settings and the overview offer it; "Download all" moved to the account's Settings page. (requested in the project thread)
- 2026-12-01: Until an account's first page exists, its overview hides the dashboard and shows a small onboarding card (copy the prompt, then a live "waiting for the first memory" state). `accounts.onboarded_at`, set when the first page is created, gates it instead of counting pages. The prompt names the account and whether it's personal or a team's, and /setup.md has the assistant ask what the memory is for and seed the first pages from the answers. (Anton, in the project thread)
- 2026-12-01: The web app uses the design system in full: the sidebar-07 shell (account switcher, icon-collapsible sidebar that becomes a sheet on phones, user menu with Settings and Sign out), a site header with breadcrumb and a light/dark/system theme menu, and the Typography styles for rendered Markdown. Theme and sidebar state live in cookies so the server renders them and live refreshes keep them. Content pages are single column; a memory page reads as one Markdown article with its links, backlinks and sources stacked below. Still ERB + Stimulus, no React; Anton's React question is open. (Anton, project thread)
- 2026-12-01: Performance matters a lot: dashboard counts are counter caches on the account (`memory_kind_counts`, `merged_memories_count`, `memory_sources_count`, `memory_changes_count`), recounted after the writes that change them rather than counted on each page view, and list pagination reads them instead of counting. (Anton, project thread)
- 2026-12-01: The signed-in web app is rebuilt as React pages through Inertia (inertia_rails, @inertiajs/react, React 19) using the design system's own shadcn/ui components, vendored with the shadcn CLI, instead of ERB ports of their classes. Mobile first, then tablet, then desktop; still single column, plain form posts with errors returned as Inertia props, pagy, and live updates through the account's stream. This answers Anton's React question and supersedes "still ERB + Stimulus, no React" above. Public pages stay ERB. (Anton, project thread: "use them, make our app proper / mobile view first, tablet, then desktop")
- 2026-12-02: Memory is read-only on the web: only assistants write it, over MCP. The new and edit pages, the "New memory" buttons, restoring a version and the per-page `.md` download are removed; the account-wide "Download all" in Settings stays. A page's History opens in a dialog that shows each change, where it came from, its reason and only the lines it removed and added. The header row holds the breadcrumbs and the page's own actions; "Connect an assistant" and the theme moved into the account menu. Memory pages format the writer's conventions (fact tags as badges, sources as a muted line, a dated timeline, empty sections hidden). (Anton, project thread)
- 2026-12-02: Agents never edit pages directly; they state facts and corrections with `memories_save` (renamed from `memories_create`, which still answers but isn't listed) and the writer decides. The writer returns only its changes for an existing page (exact replacements and lines added to Facts, Relations or Timeline), not the whole page, so a save costs the same on a long page as on a new one. It rejects a statement whose subject can't be told and says what's missing. The bare `memories_index` shows each account's newest 100 pages and says how many more a search reaches; the instructions no longer tell assistants to read it first. Source references with fact retirement for connector items went into the v2 plan. Memo: https://claude.ai/artifact/NbC1RSVi75vbQvbPZLwhTB. (Anton, project thread)
