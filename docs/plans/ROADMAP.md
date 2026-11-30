# Roadmap

The product: shared Markdown memory for people and teams. Claude, ChatGPT and other agents read and write it through one MCP server per account, and people use it through the web app. Memory stays accurate without anyone curating it by hand.

This file says what is being built now, what comes next, and what was decided. Each plan in this folder is one stage of the product. A plan has a tech plan (the design) and build tasks (milestones with "Done when").

## Versions

Every version of the product lives in this one repository and one Claude project. This table is the only place that says which version is current; other docs and the project instructions point here.

| Version | Plan files | Status |
| --- | --- | --- |
| v1: core memory | `memory-v1-tech-plan.md`, `memory-v1-build-tasks.md` | Current |
| v2: connectors | not written yet | Next |

To work on a version, read its two plan files. To switch the current version, change the Status column in a pull request the owner merges.

## Now

- **v1: core memory.** `memory-v1-tech-plan.md`, `memory-v1-build-tasks.md`. This covers accounts and members, memory pages with typed links and versions, keyword plus semantic search, the automated write pipeline, nightly maintenance, in-app chat and the MCP server.

## Next (not planned in detail yet)

- **v2: connectors.** One Gmail, Calendar, Drive and similar connection per account. They search the person's own data on demand, and only what the person chooses to share becomes memory.
- Pilot feedback decides the rest. Add items here only after real usage shows they are needed.

## How a new stage starts

1. A planning thread writes `memory-vN-tech-plan.md` and `memory-vN-build-tasks.md` in the v1 format. It updates this file and opens a pull request.
2. The owner reviews and merges that pull request by hand. Plans and this roadmap are protected paths.
3. Builder and reviewer threads then work through the new build tasks the same way as v1.

## Decisions

Record lasting product and architecture decisions here as one dated line each, with a link to the pull request.

- 2026-11-30: UUIDv7 primary keys for every table, generated in the app. The starter's unreleased RubyLLM, chat, message and Active Storage migrations are converted to uuid before the first deploy. Reason: account ids are part of permanent MCP connector URLs, and switching key types later is costly. (decided in the project thread)
- 2026-11-30: Changes are pushed straight to main; no pull requests. (decided in the project thread)
- 2026-11-30: Sign-in is by magic link, not password. One flow covers sign-in and sign-up: an emailed one-time link (15 minutes) opens a confirm page, and confirming creates the user on first use. Library-owned Solid Queue/Cache/Cable tables keep their bigint keys. (decided in the project thread)
- 2026-11-30: GBrain (github.com/garrytan/gbrain, MIT) and Perplexity's memory are reference designs: borrow ideas that fit the plan's scope and principles, keep the MIT notice on any copied code, and note adopted ideas in the tech plan. (decided in the project thread)
