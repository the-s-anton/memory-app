# Memory v1: tech plan

Source of truth for what v1 builds. Exported from the planning doc on 2026-11-30. Build order lives in `memory-v1-build-tasks.md`.


v1 is one Rails app: a **shared memory** of Markdown pages with simple typed links, searched by keyword and by meaning, and reachable from Claude, ChatGPT or any MCP client through **one MCP connector per person** that reaches every account they belong to (changed 2026-12-01 from one connector per account; see ROADMAP). Connectors to Gmail, Calendar and other tools are **deferred to v2**; people keep using their assistant's built-in connectors alongside our memory. Final version for the build agent, November 30, 2026.

Architecture (diagram in the planning doc): Claude, ChatGPT and other MCP clients (one connector per account) and the web app (chat, memory, history, account switcher) both go through the Rails app, which resolves the account from the URL and checks it against the session or the MCP token. Inside one account: search (keyword + semantic, fused) reads memory; every write goes through the write checks (validate, verify, version) before it reaches memory; nightly maintenance reads memory and submits merges and link fixes through the same checks.

Assistants and the web app go through the same three memory tools and the same authorization rule. Every write passes the automated checks and leaves a version behind.

## v1 scope and principles

**What v1 does.** A person signs up, gets a personal account, can create or join other accounts (for example a work account), and adds the app as a connector in Claude or ChatGPT once. From then on the assistant can search the memory of every account they belong to, read pages with their links, and save new memories, which are checked and applied automatically. The web app adds a chat, a memory browser with page history, and an account switcher.

**Principles**

1. **Accounts are the boundary.** Memory and members belong to one account, and nothing is stored across accounts. A person's one MCP connector reads every account they belong to, labelling each page's account, and writes only to the account it names (2026-12-01, Anton): reading spans accounts, writing never does silently.
2. **Every write is checked automatically.** Assistants and people submit changes; the app validates, verifies and applies them without anyone reviewing a queue. Bad changes are rejected with a reason.
3. **Every write can be undone.** A version snapshot is taken before any change, so automation can be bold without losing history.
4. **Markdown in Postgres, not files.** Each memory is a Markdown page in a `body` column. Export to `.md` is a download, not the source of truth.
5. **Sources are links.** Facts and timeline lines carry a source: a Markdown link when there is a URL, a short `[Source: ...]` note when someone just said it.
6. **Links, not a graph engine.** One `memory_links` table, five relation types, parsed from the Markdown with a regex. One hop of neighbours in results; no traversal.
7. **Keyword and meaning.** Every search runs Postgres full-text search and pgvector and fuses the lists. An index of all pages is available up front.
8. **No connectors in v1.** Claude and ChatGPT already connect to Gmail, Calendar and Drive; ours come back in v2 if users need more.
9. **Follow the docs.** RubyLLM's Rails guide, the official MCP Ruby SDK, Doorkeeper, neighbor and the starter's AGENTS.md, as written, before anything custom.

**What we take from GBrain, and what we leave**

| Take | Leave |
| --- | --- |
| Page shape: current summary on top, dated timeline below | Git-backed Markdown files as the source of truth |
| Typed links parsed from the page without an LLM call | Graph traversal and graph-weighted ranking (a modest recall gain in its own benchmark) |
| Keyword plus vector search, fused; since 2026-12-01 also its chunk-level embeddings, rare-word keyword fallback and a reranker | Its query expansion |
| Duplicate people merged only on a shared identifier; decisions remembered | The nine-phase dream cycle, salience, contradiction probes, takes, bets, life chronicle |
| Inline \[Source: ...\] citations; a full snapshot on every page update | 198 tools; we ship three |

## Stack and setup

Build on the rails-starter as it is: Rails 8.1.4, Ruby 4.0.6, PostgreSQL, Solid Queue/Cache/Cable, Hotwire with Vite and TypeScript, Tailwind, Minitest with WebMock, Fly. It already ships RubyLLM 2.2.0 with Schematist 1.1: `Chat` (`acts_as_chat`), `Message` (`acts_as_message`), `ApplicationAgent` (`chat_class Chat`), `Chats::ReplyJob` on the `ai` queue, and RubyLLM's migrations.

| Add | How | Why |
| --- | --- | --- |
| Authentication | `bin/rails generate authentication`, then passwords replaced by magic links (decision 2026-11-30) | Rails 8's own sessions; a one-time emailed link signs people in and signs new people up |
| Keyword search | Postgres full-text search on a stored, GIN-indexed `search_document`; migrations enabling `pg_trgm` and `unaccent` | Weighted full-text plus trigram similarity for names, slugs and typos; both extensions are supported on Fly Managed Postgres ([Fly docs](https://docs.fly.io/postgres/extensions.md)) |
| Semantic search | `bundle add neighbor`; migration enabling `vector`; `t.vector :embedding, limit: 1536` with an HNSW index | RubyLLM doesn't wrap vector stores; its memory guide uses exactly this |
| MCP endpoint | `bundle add mcp` (official Ruby SDK) | Stateless server called from a Rails controller |
| OAuth for assistants | `bundle add doorkeeper` plus a small client-registration endpoint and two discovery documents | Claude and ChatGPT connect through OAuth with PKCE |
| Markdown rendering | `bundle add commonmarker` | Render memory pages safely in the web app |

ParadeDB's `pg_search` Postgres extension (BM25 ranking) is not available on Fly Managed Postgres; built-in full-text search and `pg_trgm` are. The `pg_search` Ruby gem was used until 2026-12-01 and removed: its ranking subquery ignores the caller's scope, so every search read every account's pages.

**RubyLLM, per its Rails guide (what's left in the starter):**

1. Add `belongs_to :account` and `belongs_to :membership` to `Chat`, plus a `reply_error` column. Don't add a content presence validation to `Message`: streaming and tool-call messages can be empty.
2. Turn on message broadcasting (`config.broadcast_messages = true`) and render chats with `turbo_stream_from @chat` and one partial per role.
3. Keep the documented flow: the controller calls `chat.ask_later(content)` and enqueues the reply job; the job completes through the agent and re-enqueues while the chat is still running. Keep the starter's `retry_on`; add `discard_on RubyLLM::BadRequestError` and record `reply_error`.
4. `bin/rails generate ruby_llm:agent MemoryAgent`, with instructions in `app/prompts/memory_agent/instructions.txt.erb` and RubyLLM tools under `app/tools/memory_agent/` that call the same model methods as the MCP tools.
5. `bin/rails generate ruby_llm:schema` for `MemoryChangeSchema and MemoryMergeSchema`.
6. Embed with `RubyLLM.embed`. Check the result accessor (`vector` or `vectors`) in the installed 2.2.0 gem before writing the callback; the stable and next docs differ.

## Accounts and members

A person has one `User` and many accounts through `Membership`. Every person gets a personal account at sign-up and can create or join others. This keeps personal and work memory apart without any filtering logic: each account is its own world.

- **Sign-in and sign-up are one magic-link flow.** A person enters an email address and gets a one-time link; opening it shows a confirm button (so mail scanners that prefetch links can't use it up), and confirming signs them in, creating the user on first use.
- **Sign-up** creates the `User`, a personal `Account` (`personal: true`) and an owner `Membership` in one transaction. Personal accounts can't take invitations.
- **URL-scoped accounts**, as in 37signals' Fizzy: account pages live under `/accounts/:account_id/...`, a controller concern sets `Current.account` and `Current.membership` from the URL through the signed-in user's memberships, and a missing membership is a 404.
- **Account switcher:** a menu of the user's memberships in the header. No session-stored "current account", so two browser tabs on two accounts can't interfere.
- **Roles:** `owner` and `member`. Owners invite, remove members, rename and delete the account. Every member can search, add and edit memory in that account.
- **Invitations:** an owner invites by email; the invitee signs in or signs up through a one-time link and gets a `member` membership. (Milestone 7; v1 can start with personal accounts only.)
- **One MCP connector per person** (2026-12-01, replacing one connector per account). The person-wide URL `/mcp` reaches every account the token's user belongs to at the moment of each call. Each account's own URL, `/accounts/:account_id/mcp`, still works and reaches that account alone, for someone who wants a work-only connector. OAuth tokens belong to the user; a token made from an account's URL carries that `account_id` and is accepted only there, and a person-wide token (no `account_id`) only at `/mcp`.

## Data model

Nine application tables, plus what the generators add (sessions, chats, messages, RubyLLM's and Doorkeeper's tables). Everything hangs off `Account`. Pick the primary-key type once, before the first application migration. All enums are string columns with frozen mappings, per the starter's code style.

| Model (table) | Key columns | Notes |
| --- | --- | --- |
| `User` (`users`) | `email_address` | From the authentication generator, with `Session`; no password |
| `MagicLink` (`magic_links`) | `email_address`, `token` (`has_secure_token`), `expires_at` | One-time sign-in link, valid 15 minutes; consuming it finds or creates the user |
| `Account` (`accounts`) | `name`, `personal` (boolean, default false), `memories_maintained_at` | Personal accounts have exactly one member and no invitations. `memories_maintained_at` is when the last nightly maintenance run started |
| `Membership` (`memberships`) | `account_id`, `user_id`, `role` (`owner`, `member`) | Unique on account and user |
| `Account::Invitation` (`account_invitations`) | `account_id`, `inviter_id` (membership), `email_address`, `token` (`has_secure_token`), `accepted_at` | One-time link; accepting creates a `member` membership |
| `Memory` (`memories`) | `account_id`, `creator_id` (membership), `slug`, `title`, `kind` (`person`, `company`, `project`, `topic`, `note`), `summary` (one line, derived), `body` (Markdown), `aliases` (string array), `status` (`active`, `archived`), `merged_into_id`, `embedding` (vector 1536), `embedding_model`, `content_digest` | Unique on account and slug. HNSW index on `embedding`; trigram GIN index on `title`. `summary` is the first sentence of the page, cut to 160 characters, for the index |
| `Memory::Change` (`memory_changes`) | `account_id`, `memory_id` (set once applied), `submitted_by_id` (membership, empty for maintenance), `origin` (`mcp`, `chat`, `web`, `maintenance`), `kind` (`create`, `append`, `edit`, `merge`, `archive`), `target_slug`, `markdown` (what was submitted), `source_url`, `status` (`pending`, `applied`, `rejected`), `decision_reason`, `confidence`, `model` | The operation record for every write: persisted before any check runs, then applied or rejected with a reason |
| `Memory::Version` (`memory_versions`) | `memory_id`, `account_id`, `change_id`, `title`, `kind`, `aliases`, `body`, `created_at` | Snapshot of the previous state, written before every applied change. Append-only |
| `Memory::Link` (`memory_links`) | `account_id`, `source_id`, `target_id` (empty while unresolved), `target_slug`, `relation`, `origin` (`parsed`, `manual`) | Unique on source, target slug and relation; rebuilt from the Markdown on save. An unknown slug is stored as an unresolved link and resolves when a page with that slug is created |
| `Memory::PairDecision` (`memory_pair_decisions`) | `account_id`, `memory_id`, `other_memory_id`, `outcome` (`merged`, `related`, `distinct`), `evidence_digest`, `reason` | What maintenance decided about two look-alike pages. Unique on the ordered pair; a pair is checked again only when its evidence digest (kind, titles, identifiers) changes |
| `ToolInvocation` (`tool_invocations`) | `account_id`, `membership_id`, `tool`, `status`, `duration_ms`, `arguments` (filtered) | Audit trail of MCP and in-app tool calls, without results |
| `Chat`, `Message` (+ RubyLLM tables) | `account_id`, `membership_id`, `reply_error` on `chats` | From RubyLLM's installer, already in the starter |
| Doorkeeper tables | registered clients, grants, tokens; resource owner = user; `account_id` on grants and tokens | `account_id` binds a token to one account's URL; empty means the person-wide URL. Every call re-checks membership |

`memories.search_document` stores each page's weighted words (title A, aliases B, body C; English dictionary, accents removed) with a GIN index; `Memory::Searchable` rebuilds it on save. Building it per query took 0.6 s per keyword list at 1,000 pages and 13 s at 25,000.

## Memory format and links

A memory is one Markdown page about one thing: a person, company, project, topic or standalone note. GBrain's page shape (summary on top, dated timeline below) plus Basic Memory's relation lines give enough structure for links and dedupe without a schema per kind.

```markdown
---
title: Jane Doe
kind: person
aliases: [Jane D., jane@acme.com]
---
Jane is CTO at Acme and the decision-maker on infrastructure spend. Prefers short written updates over calls.

## Facts
- [role] CTO at Acme since March 2025 ([source](https://www.linkedin.com/in/janedoe-example))
- [preference] Weekly written updates, no status calls [Source: Anton via Claude, 2026-11-20]

## Relations
- works_at [[acme]]
- related_to [[project-atlas]]

## Timeline
- **2026-11-20** | Agreed to a 4-week pilot of Atlas [Source: Anton via Claude, 2026-11-20]
- **2026-10-02** | Intro call after the Rails meetup ([source](https://lu.ma/rails-sf-oct-example))
```

**Format rules**

- Frontmatter holds only `title`, `kind` and `aliases`; they are copied into columns on save. The body is stored exactly as written.
- The first paragraph is the summary: current understanding, rewritten when it changes. Its first sentence becomes the page's one-line `summary` in the index.
- `## Facts` lines start with `- [category]`; `## Timeline` lines start with a bold date and `|`, newest first, and are append-only (GBrain's timeline format).
- Every Facts and Timeline line ends with one source: a Markdown link `([source](https://...))` when there is a URL, or `[Source: who via where, YYYY-MM-DD]` when someone simply said it. Sources are only links or that short note; nothing is fetched or stored from them.
- `slug` comes from the title on creation (lowercase, hyphenated, unique per account) and doesn't change when the title does.
- `[[slug]]` points to another memory in the same account. An unknown slug stays as text and is listed on the page as an unresolved link until a page with that slug exists.

**Links (the small graph).** `Memory::Linkable` parses the body with a regex on every save and rebuilds that memory's `parsed` links in one transaction, with no LLM call.

| Relation | Written as | Example |
| --- | --- | --- |
| `works_at` | `- works_at [[slug]]` | Jane works at Acme |
| `part_of` | `- part_of [[slug]]` | A workstream is part of a project |
| `related_to` | `- related_to [[slug]]` | Jane is related to Project Atlas |
| `supersedes` | `- supersedes [[slug]]` | A new pricing decision replaces an old one |
| `mentions` | any inline `[[slug]]` in prose | Generic reference |

The relation list is a constant on `Memory::Link`. Add one only when a real question needs it. Page views and `fetch` show links and backlinks; search results include one hop of neighbours. No multi-hop traversal in v1; if it's ever needed, a recursive CTE on the same table is enough.

**Versions.** Every applied change (create, append, edit, merge, archive, restore) first writes a `Memory::Version` snapshot of the previous state, linked to the `Memory::Change` that caused it. The page's history view shows each version, why it changed, and a diff. Restoring an old version is itself a change, so history is never rewritten. Both reference systems do this: GBrain stores a full snapshot in `page_versions` on every page update, and Perplexity's Brain keeps page history in git. Versions are what let the write checks run without a person in the loop.

## Memory examples

Three more pages from the same account, to show the range. Each is one subject, readable on its own, with sources on every fact.

**A company**

```markdown
---
title: Acme
kind: company
aliases: [Acme Inc., acme.com]
---
Acme is a 60-person logistics software company and our first pilot customer for Atlas. Budget sits with [[jane-doe]].

## Facts
- [size] About 60 employees ([source](https://www.linkedin.com/company/acme-example))
- [contract] Pilot priced at $2,000 per month, billed monthly [Source: Anton via ChatGPT, 2026-11-24]

## Relations
- related_to [[project-atlas]]

## Timeline
- **2026-11-24** | Pilot order form signed ([source](https://docs.google.com/document/d/acme-order-form-example))
```

**A project**

```markdown
---
title: Project Atlas
kind: project
aliases: [Atlas]
---
Atlas is the 4-week pilot of our memory app with Acme, running Dec 1–26, 2026. Success means Acme's team saves at least 50 memories and uses search weekly.

## Facts
- [goal] 50+ memories saved and weekly search use by Acme's team [Source: Anton via Claude, 2026-11-20]
- [owner] Anton runs the pilot; Jane is the sponsor at [[acme]] [Source: Anton via Claude, 2026-11-20]

## Relations
- related_to [[acme]]
- related_to [[jane-doe]]

## Timeline
- **2026-11-26** | Kickoff scheduled for Dec 1 ([source](https://calendar.google.com/event?eid=atlas-kickoff-example))
```

**A decision note, replacing an older one**

```markdown
---
title: Pilot pricing, December 2026
kind: note
aliases: []
---
Pilots are priced at $2,000 per month, billed monthly, with no annual commitment. This replaces the October rule of free pilots.

## Relations
- supersedes [[pilot-pricing-october-2026]]
- mentions [[acme]]

## Timeline
- **2026-11-24** | Decided after the Acme negotiation [Source: Anton via ChatGPT, 2026-11-24]
```

**How a change looks when it arrives.** An assistant sends plain Markdown for one subject, for example `memories_create` with `title: "Jane Doe"` and a new fact line `- [role] CEO at Acme since 2026-12-01 ([source](https://acme.example/news/new-ceo))`. The write pipeline finds the existing `jane-doe` page, sees that the new role contradicts the old one, rewrites the summary, replaces the role fact, adds a dated timeline line, keeps the old text in a version, and answers: applied to `jane-doe` as an edit, with the reason.

## Search

Every search runs three candidate queries over the account's active memories, fuses them, and lets a reranker take a second look at the best candidates. Keyword search finds exact things: names, email addresses, invoice numbers, acronyms like "SOC 2". Semantic search finds paraphrases: "who owns infra budget" finding Jane's page. Either alone misses half the questions people actually ask; GBrain uses the same hybrid.

1. **Keyword.** Pages whose `search_document` holds every query word (English stems, prefix matching, accents ignored), ranked by `ts_rank`, then pages whose unaccented title has trigram similarity of at least 0.3 to the query, for misspelled names. Both read only the searched account's rows. Take the top 20.
2. **Rare words.** Questions rarely share every word with their answer ("how often are secrets rotated?"), so a second keyword list takes pages holding any of the query's words (up to 12), ranked by the summed BM25 inverse document frequency of the words each page holds. A page with the one rare word beats pages repeating common ones, as in GBrain's OR fallback (`src/core/search/keyword-or-rarity.ts`). Top 20.
3. **Semantic (neighbor, chunk level).** Each page is split into ~150-word chunks (`Memory::Chunk`, GBrain's recursive delimiter chunker: paragraphs, lines, sentences, clauses, words; merged up to 1.5 times the target; 50 words of sentence-aligned overlap; a heading stays with the text after it). Each chunk is embedded as "title, aliases" plus its text. The query is embedded once; a page ranks by its closest chunk, so a fact deep in a long page is not diluted by the rest of it. Top 20 pages from the 100 nearest chunks.
4. **Fuse.** Reciprocal-rank fusion in Ruby: each memory scores the sum of `1 / (60 + rank)` across the three lists. An exact slug, title or alias match goes first.
5. **Rerank.** The top 20 fused candidates (after exact matches) go to `MemoryRerankerAgent` with each candidate's title and its chunk closest to the query; the model scores each 0 to 10 and the candidates are reordered by score, ties in fused order. It runs with a 5-second timeout and fails open: on any provider error or an answer that doesn't score every passage, the fused order stands. The model is `config.x.memory_rerank_model` (`MEMORY_RERANK_MODEL`, default `gpt-6-luna` with reasoning off; blank turns it off).
6. **Return** the top 10: slug, title, kind, a snippet (the keyword highlight, or the closest chunk, or the page's first 300 characters), which method matched (`keyword`, `semantic` or both), and one hop of links.

If the embedding call fails, return keyword results and say so in the result, rather than failing the search. The limits (20 candidates, 10 results, the fusion constant 60, the trigram threshold, and a semantic cosine-distance cutoff of 0.75 so unrelated pages don't fill the list) are named constants in `Memory::Searchable`, starting values to tune against real questions. An exact slug, title or alias match is labelled `exact`. Highlights come from Postgres `ts_headline` over the page without its frontmatter. Highlighted words are wrapped in the private-use characters `Memory::HIGHLIGHT_START`/`HIGHLIGHT_STOP` (never Markdown `**`, which pages use themselves); each surface renders them, `<mark>` on the web and its own marker in MCP results.

**Embedding writes.** `Memories::EmbedJob` runs after every body change: it re-chunks the page, reuses the stored vector of every chunk whose input text is unchanged (keyed by a SHA-256 of that text), embeds only the new chunks in batched requests of up to 64 texts, and replaces the page's chunks in one locked write, skipped when the page changed meanwhile (that edit enqueued its own job). The page's own `embedding` becomes the normalized mean of its chunks, for nightly maintenance's neighbour check.

**Misspelled names (2026-12-02).** A query word of letters that no page holds is compared, by Levenshtein distance (fuzzystrmatch), with the account's vocabulary of title and alias words (`memory_name_words`, a few thousand distinct words per account, kept on save and pruned on forget); pages whose names hold the corrections, plus any other query words, form their own fused list, and the reranker reads the query with the best match's names in place of the misspellings. Typo questions at 20,600 pages went from 0.33 to 0.92 R@5 (GBrain 0.33); the lookup takes 10 to 20 ms.

**Scale.** Chunks carry their `account_id` and an HNSW index (cosine). Since 2026-12-02 both vector columns are `halfvec(1536)` with `halfvec_cosine_ops` HNSW indexes: on the 20,600-page scale corpus (49,600 chunks) that took the database from 1,243 MB to 687 MB and the chunk index from 389 MB to 195 MB, so a plan holds twice the chunks in memory. Search takes the account's 100 nearest chunks first and only then joins active pages, so Postgres walks the HNSW index in a large account and scans the account's chunks exactly in a small one; filtering pages first would force a full scan of the account. Queries run with `hnsw.iterative_scan = relaxed_order` and `hnsw.ef_search = 100`, so a filtered index scan keeps going until it has enough rows; this needs pgvector 0.8 or later, which the migration checks. Measured on a synthetic table of 220,000 random 1536-dimension chunks: 25 to 45 ms for an account with 100,000 chunks (index) and 20 to 40 ms for one with 4,000 (exact). The keyword lists read `search_document` through its GIN index: 5 to 20 ms for a rare word at 1,000 and 25,000 pages on the same machine.

**Measuring it.** `test/evals/retrieval_eval.rb` (not in `bin/ci`; see `test/evals/retrieval/README.md`) runs 50 questions over a fixed 167-page fictional account and reports R@5 (an answering page in the top five) and MRR. Offline it uses open models standing in for OpenAI: nomic-embed-text-v1.5 embeddings and a cross-encoder for the reranker. Results on 2026-12-01:

| Search | R@5 | MRR | Buried facts R@5 |
| --- | --- | --- | --- |
| Before: one embedding per page, keyword AND only | 0.74 | 0.70 | 0.62 |
| 300-word chunks (GBrain's size) + rare words | 0.94 | 0.86 | 0.88 |
| 150-word chunks + rare words | 1.00 | 0.89 | 1.00 |
| + reranker, ms-marco-MiniLM-L-12 stand-in (as shipped) | 0.96 | 0.95 | 1.00 |
| + reranker, bge-reranker-base stand-in | 0.92 | 0.88 | 0.96 |
| Stored tsvector, keyword lists scoped to the account (stemmed prefix terms), no reranker | 1.00 | 0.92 | 1.00 |
| Same, + reranker (ms-marco stand-in) | 0.96 | 0.95 | 1.00 |

Chunking and the rare-word list carry most of the gain; the 150-word target beat GBrain's 300 on these fact-style questions. A question-answering reranker puts the answer first more often (MRR 0.89 to 0.95) but pushed two paraphrase answers from the top five to sixth or lower (blending its order with the fused order by RRF gave 0.98 and 0.92, so it isn't done); a weaker cross-encoder lowered both numbers, so the reranker's model matters. The production reranker (`gpt-6-luna`) has not been measured: run the eval once live with an OpenAI key and turn it off (`MEMORY_RERANK_MODEL=`) if it doesn't beat the first stage. The eval is near its ceiling; add harder questions before the next search change.

**The index.** Assistants get a compact map of the account before they search, as Perplexity's Brain does (its randomized test found prefilling the index cut memory-related dissatisfaction by 6.9%). The index lists every active page as `slug · kind · title · summary`, most recently updated first, capped at 300 lines. It's served as an MCP resource and returned by `memories_index` when called without a query.

## Write pipeline and nightly maintenance

Nobody reviews a queue. Every write, from an assistant, the in-app chat, the web editor or the nightly job, becomes a `Memory::Change` that is checked and then applied or rejected on its own. Versions make every applied change reversible.

Write pipeline: Submit (MCP, chat or web) → Record (`Memory::Change` saved) → Validate (rules, no LLM; failure → rejected) → Find subject (slug, alias, search) → Verify (one LLM decision; reject → rejected) → Snapshot (version of the old page) → Write page (links, summary, embed) → Applied (result sent back). A rejection sends its reason back and leaves memory unchanged.

A change is rejected either by a rule before any LLM call or by the verifier; anything else is snapshotted, written and answered.

**One change, start to finish** (`change.apply`, run inline for MCP and chat calls with a 20-second budget, otherwise by `Memories::ChangeJob`):

1. **Record.** `account.memory_changes.create!` stores what was submitted, by whom, from where, before any check runs.
2. **Validate (no LLM).** Frontmatter has only allowed keys; `kind` is known; relation lines use known relations; every Facts and Timeline line has a source (a URL with `http` or `https`, or the `[Source: ...]` note); the page is under the size limit; nothing matches secret patterns such as API keys, passwords or card numbers. Any failure rejects the change with the rule that failed.
3. **Find the subject.** Exact slug, title or alias match first, then the top three hybrid search results, so a new "Jane D." fact lands on `jane-doe` instead of creating a duplicate.
4. **Verify (one RubyLLM call with `MemoryChangeSchema`).** Given the submission and the candidate pages, the model returns a decision: `create`, `append`, `edit` (when new information contradicts the page), or `reject` (transient chatter, a fact about the wrong subject, unsupported or unsourced claims), plus the target slug, the final Markdown, a reason and a confidence. The app re-runs step 2 on the final Markdown; invalid output is a rejection, never coerced.
5. **Apply.** In one short transaction: snapshot a `Memory::Version`, write the page, rebuild links, update `summary` and `content_digest`. Embedding runs after commit.
6. **Answer.** The caller gets `applied` (with the slug and what changed) or `rejected` (with the reason), so the assistant can tell the user exactly what happened.

**As built in milestone 3.** The web editor and restores submit `origin: web` changes with their kind and target already decided: they pass the same rules and are versioned, but skip subject lookup and the writer model, because a person editing the page is the decision. Candidates also include keyword matches that have no embedding yet, so a save right after another about the same subject finds the page the first one created (embedding runs after commit) instead of creating a duplicate. Writer decisions are also rejected when confidence is under `Memory::Change::MINIMUM_CONFIDENCE`, when they target a page outside the candidates, or when an append or edit drops an existing Timeline line. Rejection reasons start with the rule name (`missing_source: ...`). The inline budget caps the query embedding at 5 seconds and gives the writer the remaining time as its request timeout; `Memories::ChangeJob` retries provider failures five times, then rejects with `provider_unavailable`. If the page changed while the writer decided, the change stays pending and the job decides again. The page size limit is `Memory::BODY_LENGTH_LIMIT` (20,000 characters). **Long timelines (2026-12-02).** The Timeline section no longer counts toward that limit; a whole page may reach `Memory::PAGE_LENGTH_LIMIT` (100,000). The writer and merge models read each page with only its newest `WRITER_TIMELINE_LINES` (20) timeline lines, and code keeps every earlier line under the new ones (merges keep both pages' lines, sorted newest first), so a model can no longer drop or reword timeline history and a long-lived page costs the same to update as a new one. `fetch` shows 50 timeline lines a call, newest first, and pages back with `timeline_cursor` (see Pagination below). This replaces the rule that rejected an append or edit dropping a Timeline line. **Changes, not pages (2026-12-02).** For an append or edit the writer returns only its changes (`MemoryChangeSchema` `replacements`: exact page text found once and its new text; `additions`: list lines for Facts, Relations or Timeline), and `Memory.patched` applies them, so the answer grows with the change instead of the page and lines the writer wasn't shown stay untouched. A replacement whose text isn't on the page exactly once, or an addition that isn't a list line, is `invalid_output`. Create still returns the whole new page. The writer rejects a statement whose subject can't be told, naming what's missing. A change rejected for a secret keeps its Markdown with the secret replaced by `[REDACTED]`. Only a decision note archives the notes it supersedes, and each archive is recorded as its own applied `archive` change. Submitted text and candidate pages cannot open or close the writer prompt's data markers.

An edit never deletes evidence: the summary and facts are rewritten, the old text stays in the version, and the timeline gains a dated line. A contradicted decision note is archived and linked with `supersedes`, not deleted.

**Nightly maintenance** (`Memories::MaintenanceJob`, a recurring Solid Queue task). Every fix goes through the same change pipeline with `origin: maintenance`, so it is versioned and reversible:

1. **Exact duplicates** (same `content_digest`, title or alias in the same account and kind) are merged into the older page.
2. **Likely duplicates.** For pages changed since the last run, the five nearest neighbours by cosine distance in the same kind go to one `MemoryMergeSchema` call. Pages are merged automatically when the model is confident and, for `person` and `company` pages, they also share an identifier (an email address, domain or profile URL in aliases or sources). Otherwise they are linked `related_to` and left separate. This is GBrain's rule: two people with the same name are never merged on a name alone.
3. **Links.** Unresolved `[[slugs]]` that now match a page start resolving; links to archived pages point to the page that replaced them.
4. **Merges** keep both bodies in versions, union aliases, repoint links, and archive the duplicate with `merged_into_id`.

Thresholds (merge confidence, similarity, neighbour count, model calls per run) are named constants on `Memory::Maintenance`, and the size limit is `Memory::BODY_LENGTH_LIMIT`, all starting strict and tuned on real data.

**As built in milestone 6.** `Memories::MaintenanceJob` runs at 3am (`config/recurring.yml`) and enqueues one run per account; `Memory::Maintenance` does the work. A run checks the active pages changed since the previous run started (all of them the first time): candidates are same-kind pages with the same content digest, title or alias, plus the five nearest neighbours under `NEIGHBOUR_MAX_DISTANCE` (cosine 0.3). Same non-empty content merges without a model call (people and companies only with a shared identifier; otherwise the pair goes to the model). Any other pair goes to `MemoryMergerAgent` (`MemoryMergeSchema`) once, at most `PAIR_CHECKS_PER_RUN` (200) per run; when a run reaches that limit, the next run resumes from the first page it didn't finish. Storing a page's embedding touches `updated_at`, so a page embedded after a run still gets its neighbour check. A same-subject answer at `MERGE_CONFIDENCE` (0.8) or above merges when `Memory#mergeable_with?` allows it; a less certain one, or a person or company pair with no shared identifier, gets a `- related_to [[older]]` line on the newer page; a different-subject answer changes nothing. Every outcome is stored as a `Memory::PairDecision`. The merged page keeps the older page's title, slug and kind, gains both pages' titles and aliases as aliases, and must keep every Facts and Timeline line from both pages; it is submitted as a `merge` change through the write pipeline (rules and version), then the duplicate is archived with `merged_into` by its own `archive` change, which also snapshots it. When the two pages disagree about something that changes over time, the merger is shown each page's last-updated date and told that the most recently dated evidence wins, whichever page holds it; it strikes through each replaced Facts line (`- ~~[role] ...~~ [Source: ...]`, GBrain's superseded-fact marking) and the summary states only the current truth. The evidence check ignores the `~~` marks, so a struck line still has to keep its words and source. Invalid model output, a merged page that drops evidence, or a page that changed while the model decided leaves both pages as they are and records no decision. Links to a merged page resolve to its replacement whenever links are rebuilt, and the run's link repair resolves leftover unresolved links and links to merged pages. Link rows are derived from page text, so repairing them changes no page and needs no change record. Archiving any page (superseded notes too) now writes a version.

Identifiers (`Memory::Identifiable`) are email addresses and LinkedIn, GitHub or X profile URLs anywhere in a page's aliases or text, plus, for companies only, domains from domain-like aliases and email addresses. Emails and URLs inside `[Source: ...]` notes and Markdown source links are left out, as are LinkedIn company pages on person pages and LinkedIn person profiles on company pages, because they name who reported a fact (the chat records the member's email there), not who the page is about. Domains never identify people, since colleagues share one.

Ideas taken from GBrain's maintenance code (MIT, `src/core/entities/duplicates.ts`, `src/commands/dedupe.ts`, `src/core/wanted-links.ts`): contact and handle keys are normalized and role mailboxes (`info@`, `support@`) and free mail domains never count as identifiers (its lists are copied with attribution); a pair decision is keyed by what the pages say about identity, so a rename or new identifier is new evidence while ordinary edits don't re-ask the model; and a link waiting for a page that doesn't exist yet is kept and resolved when the page appears. Left out: its crowded-value counts, confirmation queues and owner review, cross-source identity, citation and timeline repair phases, re-embedding sweeps and contradiction probes, which are outside this plan's "Not in" line. The page's history view shows every change and its reason; restoring a version is available to anyone who wants it, but nobody has to do anything for memory to stay clean.

## MCP server

One endpoint per person, three tools. A person adds `https://<app host>/mcp` as a custom connector in Claude or ChatGPT, signs in once, and the assistant can search, read and add to memory in every account they belong to. Each account's `/accounts/<account id>/mcp` URL still serves that account alone.

**Endpoint and auth**

- `McpController#create` (person-wide) and `Accounts::McpController#create` (one account) share `McpEndpoint`, which hands each request to the official `mcp` gem's server in stateless mode (`handle_json`). A controller rather than a bare Rack mount keeps Rails' `rate_limit`, authentication and `Current` in one place.
- Doorkeeper issues authorization-code tokens with PKCE (S256) required. The resource owner is the user; the grant's and token's `account_id` (a Doorkeeper custom token attribute, copied to refreshed tokens) is set from the `resource` URL by `OAuth::AuthorizationsController`, never from a client parameter. The consent screen names the one account, or every account for `/mcp`. Each call resolves the memberships from the token's user at that moment, so leaving an account cuts it off at once.
- Client registration: support Dynamic Client Registration (a small `OAuth::RegistrationsController`, since Doorkeeper doesn't implement it) and client ID metadata documents. Claude and ChatGPT use one or the other.
- Discovery: `/.well-known/oauth-authorization-server`, and protected-resource metadata for each account's MCP URL. Check that Doorkeeper's own metadata route doesn't shadow ours.
- Scopes: `memory:read` and `memory:write`. A read-only token can't write.
- `rate_limit` on the MCP and registration endpoints; every call recorded as a `ToolInvocation`.

**Tools**, following the starter's `app/tools` convention (resource namespaces; public names derived from the class):

| Tool class | Public name | Hint | What it does |
| --- | --- | --- | --- |
| `Memories::SearchTool` | `search` | read-only | Hybrid search across reached accounts: up to 10 results with `id`, `title`, `url` (ChatGPT's search shape), slug, kind, account, match type, snippet and one hop of links |
| `Memories::FetchTool` | `fetch` | read-only | One page by id or slug: `id`, `title`, `text` (full Markdown), `url`, `metadata` (ChatGPT's fetch shape), with links, backlinks and last-updated date |
| `Memories::IndexTool` | `memories_index` | read-only | Each account's newest 100 pages (`slug · kind · title · summary`), for an overview |
| `Memories::SaveTool` | `memories_save` | write, not destructive | Submits Markdown about one subject, corrections included (optionally a target slug and a source URL). Runs the write pipeline and returns `applied` with the slug and what changed, or `rejected` with the reason. `memories_create`, its name until 2026-12-02, still answers but isn't listed |
| `Memories::ForgetTool` | `memories_forget` | write, destructive | Forgets a fact (text as the page shows it) or, without one, the whole page. Added 2026-12-02 to match GBrain's forget; see below |

**Following Anthropic, OpenAI and Stripe guidance (2026-12-02).** Search and page reads are `search` and `fetch` with the result shapes ChatGPT's deep research and company knowledge require (platform.openai.com/docs/mcp); `memories_get` (slug argument) and `memories_create` still answer but aren't listed, so renames cost no tool-list tokens. Every listed tool has a `title`, accurate annotations and an `outputSchema` its `structuredContent` matches (MCP spec 2025-11-25, server/tools; OpenAI Apps SDK). Each result carries a `hint` with the next step, as Anthropic's "Writing effective tools for agents" recommends: more matches or nothing found and what to try, a merged or archived page and where it went, timeline lines not shown, a save's linked or similar pages to update too, and for a rejection what to fix. Rejected saves and refused calls return `isError: true` so the assistant sees them as recoverable failures.

**Pagination (2026-12-02, Anton: "pagination is very important as the memory grows").** Every list an assistant reads pages with an opaque cursor, as the MCP spec does for its own lists, and each result's `hint` names the cursor to pass. `search` ranks up to `Memory::RESULT_DEPTH` (100) pages: the first `RESULT_LIMIT` are ranked exactly as before (each list's best `CANDIDATE_LIMIT`, then the reranker) and the deeper candidates follow in fused order, so later pages never reorder the first. The ranking is kept in the cache for 30 minutes under a random token tied to the query and the connection's memberships; `cursor` pages through it with no second embedding or reranker call, and an expired or foreign cursor is refused with "search again". The pages of one search count as one search in analytics. `memories_index` pages each account by (updated_at, id) position, so a page updated meanwhile moves to the top instead of shifting later lines; its cursor holds each unfinished account's position. `fetch` pages a timeline by the count of its oldest lines still to read, which stays put as new lines are added on top.

**Forgetting (2026-12-02).** `memories_forget` is deterministic, with no model in the loop. With `fact`, every list line, heading, table row or frontmatter line holding the text (any case) is removed, and prose loses only the sentences that hold it; the append-only timeline gives way. The same removal runs over the duplicates merged into the page, its earlier versions, its changes and submissions that never reached a page, and chunks holding the text are deleted at once (the next embedding rebuilds them). Without `fact` the page, its merged duplicates and their history are deleted. Either way a contentless `forget` change records who forgot something and when, not what. The reply names other pages that still hold the text, so the assistant can offer to forget it there; text in a title is refused (forget the page). Tool invocations filter the `fact` argument.

The index is also published as an MCP resource (`memory://index`) for clients that load resources into context.

The server also publishes a short prompt for assistants: read the index first; search memory before answering about people, companies or projects in this account; cite pages by slug; save durable facts the user stated or confirmed, one subject per call, with a source link when there is one; report what the save returned (applied or rejected) instead of assuming.

**Done means** it works end to end as a custom connector in Claude, in ChatGPT and in Claude Code, checked by hand and noted in the pull request.

**One connection across accounts (2026-12-01).** Every tool takes an optional `account` (name, any case, or id) that narrows the call to one reached account; an account the person can't use is refused with the list of accounts they can. `memories_index` without a query returns each account's index wrapped as `<memory_index account="Name">`; with a query it runs one hybrid search over all reached accounts (one ranking, one reranker call) and labels every result with its account. `memories_get` finds the slug in whichever account holds it and asks for `account` when several do. `memories_create` refuses, saving nothing, when the connection reaches several accounts and no `account` is named, so team facts never land in a personal account (or the reverse) by default; it submits as the person's membership in the named account. A call is recorded as one `ToolInvocation` in the account it was narrowed to, or in the person's personal account for a call across accounts, so a team's log never shows a member's personal queries. A token refreshed by the previous app version during the release that added `account_id` lost its binding; refreshes don't record their predecessor (refresh tokens are revoked at once), so `BindOAuthTokensToTheirGrantsAccount` rebinds an unbound token to the account all of its client's grants for that person name; each connector registers its own client. The server instructions list the reached accounts and the routing rule for writes. The in-app chat stays one account: its tools drop the `account` argument. The web app shows `/mcp` as the connector URL, with the account's own URL under "Connect this account only".

**As built in milestone 4.** The client names the account in the RFC 8707 `resource` parameter (the account's MCP URL, which MCP clients must send); `OAuth::AuthorizationsController` resolves it to the signed-in person's membership there, or refuses with a page explaining the connector isn't for one of their accounts. Tokens last 2 hours with refresh tokens; token and client secrets are stored hashed; memberships cascade-delete their grants and tokens. Dynamic registration accepts `none`, `client_secret_post` and `client_secret_basic`; an `https://` client_id is treated as a client ID metadata document and fetched on first use (HTTPS on 443 only, every resolved address public, connection pinned to the checked address, no redirects, 16 KB cap, refreshed after a day). Since the 2026-12-01 test deploy the authorization server metadata no longer advertises `client_id_metadata_document_supported`: claude.ai answered 403 to the document fetch from Fly, so Claude now registers dynamically instead. The consent screen shows the client's redirect host beside its self-declared name. Doorkeeper defines no well-known routes, so nothing shadows ours. A read-only token isn't shown `memories_create` and can't call it. The MCP rate limit is keyed by a hash of the bearer token, because assistants call from shared provider addresses. The assistant prompt is also sent as the server's `instructions`, since assistants rarely use a server nobody told them about (GBrain's README makes the same point). Tool text wraps page content in `<memory_page>`, `<memory_snippet>` and `<memory_index>` markers that page text cannot open or close; search highlights show as `«…»`; results also carry `structuredContent`. `ToolInvocation` stores arguments with submitted Markdown filtered (it lives on the change). The connector URL is shown on the account's Index page. Not yet built: revoking a connector in the web app (tokens end with the membership or on expiry).

## Analytics

**Per-account analytics page (2026-12-02).** `/accounts/:id/analytics` shows, for 7, 30 or 90 days, how memory grew (pages and current facts), how assistants used it (searches, page reads, saves by day, by assistant and by member; share of searches that found a page), the most read pages, accuracy proxies and upkeep. It reads only rollups, never call logs or changes: `Account::UsageDay` (account, membership, assistant, day: searches, missed searches, reads, saves; upserted by the MCP tools, counted under the same account a `ToolInvocation` is, so a cross-account search counts only in the personal account), `Account::MemoryDay` (account, day: a pages/facts/linked facts/struck facts/stale pages snapshot retaken on every page write and nightly, plus saves kept, saves turned away by rule, merges, retired notes, forgets tallied as each change settles), and `reads_count`/`last_read_at` and fact counts on each memory. Accuracy is shown as proxies, not a score: share of saves kept and why the rest were turned away (`memory_changes.rejection_rule`), facts with a link anyone can open versus an attributed note (every fact must have one or the other), outdated facts kept struck through, and pages untouched for `Memory::STALE_AFTER`. Usage tracking starts with this release; page and save history was backfilled from existing pages and changes.

## In-app chat

The web app's chat is a thin RubyLLM setup with the same three memory operations as the MCP tools, so behaviour matches what people see in Claude or ChatGPT.

- `Accounts::ChatsController` creates chats through `Current.account` with `Current.membership`; `Chats::MessagesController#create` calls `chat.ask_later(...)` and enqueues `Chats::ReplyJob`.
- The job loads the chat through `MemoryAgent`, so its instructions and tools are restored, completes with broadcasting, and re-enqueues while the chat is still running.
- `MemoryAgent`'s tools live under `app/tools/memory_agent/` (separate from the MCP tool classes) and call the same model methods: index and search, get, and create.
- Messages stream in through `turbo_stream_from @chat` with one partial per role, as the RubyLLM Rails guide shows.
- Failures set `reply_error` and render in place; rate limits and outages retry, bad requests are discarded.
- "Remember this" in chat makes the agent call create; the reply says whether it was applied and to which page.

**As built in milestone 5.** Chats belong to one membership and are private to it; the account comes from the membership. `ChatsController` (index, create, show) sits beside `MemoriesController` under `/accounts/:account_id/chats`, and `Chats::MessagesController#create` adds a message; both 404 for another person's chat and rate-limit sends to `Chat::MESSAGES_PER_MINUTE` per person. `MemoryAgent`'s tools (`MemoryAgent::IndexTool`, `GetTool`, `CreateTool`) take their name, description and argument schema from the MCP tools and answer through `ApplicationTool.answer`, so the chat sees exactly the text, data markers and write outcomes an assistant gets through the connector; saves are `origin: chat` changes submitted by the chat's membership, and only declared arguments pass through. The agent's instructions are applied at runtime (not stored), so each reply knows today's date, and allow `MemoryAgent::TOOL_ROUNDS` tool rounds per reply. Replies stream as plain text through a TypeScript port of RubyLLM's chat message controller (MIT); the saved reply replaces itself with sanitized server-rendered Markdown in which `[[slug]]` citations link to the account's pages. Searches and reads show as one line ("Searched memory for ...") without the page text; a save shows "Memory updated" with a link to the page, or "Not saved" with the reason. RubyLLM writes `reply_error` on a failed reply and clears it on the next. Not built: stopping a reply, model choice, attachments, deleting chats.

Ideas taken from the reference designs here: search memory before answering and cite the pages used as clickable links (GBrain's "brain-first" convention and its clickable page references); show each memory update in the conversation with a way to open it (Perplexity's and ChatGPT's "memory updated" notice). GBrain's per-turn reminder hook and automatic capture of entity mentions were left out: v1 saves only what the person states or confirms.

## Security

- **Isolation.** Every account-owned query goes through `Current.account`, set from the URL through the signed-in user's memberships, or, for MCP, through the memberships the token's user holds (narrowed to one account for account tokens). Tests cover cross-account access for every controller and tool.
- **Tokens.** A person-wide token reaches the accounts its user belongs to at the time of each call; an account token reaches that one account. Neither is accepted at the other's URL. Scopes separate read from write.
- **Writes are checked and reversible.** Every write goes through validation and verification, is recorded as a `Memory::Change` with its reason, and is preceded by a version snapshot. Nothing is hard-deleted.
- **Prompt injection.** Pages can quote untrusted text. Tool results return page content inside clear data markers; the verifier treats submitted text as data, and a write can only change the one subject it names.
- **Secrets.** The validator rejects anything that looks like an API key, password or card number, so memory never becomes a password store. Our own LLM keys live in Rails credentials or Fly secrets.
- **Provider data.** Only the query, the submission and the candidate pages go to the LLM provider. Use providers with zero data retention terms where offered; record the model on each change and embedding.
- **Rate limits** on sign-in, MCP and client registration, using Rails' `rate_limit`.

## Later: connectors (v2)

Not built in v1. Kept here so v2 starts from decisions already made. Build it when pilot users keep asking for something their assistant's built-in connectors don't do, such as several Google accounts at once or the same setup across Claude and ChatGPT.

- **Composio** holds OAuth tokens and runs calls through its REST API; use our own OAuth apps for Google and other consent-screen tools, and turn on "Don't store data" before the first real connection. Composio disclosed a credential incident in May 2026; review its current security documentation and DPA first.
- **One connection per toolkit per person per account:** a `connections` table unique on membership and toolkit. Personal Gmail goes in the personal account, work Gmail in the work account; tools take a toolkit name, not a connection ID. Relax it later only if users ask.
- **Search, don't sync:** connector results are fetched per request and never written to memory automatically; an assistant can save a memory from one, with the result's link as its source.
- **Tools to add:** list connections, get a connect link, search a connection, list available actions, run an action (destructive, with its own write scope, always logged).
- **Before launch:** Google's verification of restricted Gmail scopes.

## Not in v1

| Skip | Why |
| --- | --- |
| Connectors (Gmail, Calendar, Drive, Slack) | Claude and ChatGPT already have them; v1 tests memory first (see Later) |
| Markdown files in git as the source of truth | Sync conflicts, no per-account permissions; a Markdown column keeps the same format |
| Graph engine, multi-hop traversal, automatic entity extraction | Modest gain in GBrain's own benchmark; one hop of links covers most questions |
| LLM writes without checks or versions; merging people on a name alone | Namesake corruption and lost history; every write is validated, verified and versioned |
| ParadeDB BM25, a separate search service | Postgres full-text search plus pgvector is enough at v1 scale |
| API-key vault or password-manager positioning | High liability, no v1 need |
| Cross-account sharing, per-page permissions | Accounts are the boundary |
| Takes, bets, salience scores, contradiction probes, briefs, Slack bot | Single-user research features or later surfaces with no customer asking |

Step-by-step tasks for the dev agent: `docs/plans/memory-v1-build-tasks.md`.

