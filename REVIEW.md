# REVIEW.md

Rules for reviewing changes in this repository. Work goes straight to main (no pull requests), so a review thread reviews a milestone's commits after they land and pushes fixes for real bugs. Keep it short; add a rule only after the same problem shows up in two reviews.

## What Important means here

A finding is Important when it would cause one of these:

- Data from one account visible to, or changeable by, another account.
- A memory change that skips `Memory::Change`, skips the version snapshot, or hard-deletes anything.
- A secret (API key, password, token, card number) stored in memory, logged, or sent to an LLM.
- An MCP or OAuth path that accepts a token for a different account, a missing scope check, or a write reachable with `memory:read`.
- LLM output used without validation against its schema, or coerced instead of rejected.
- A network call (LLM, HTTP) inside a database transaction.
- A migration that drops or rewrites data, or a schema change without a matching model constraint.
- A behaviour change without a test, or a test that would pass without the change.

Everything else is a Nit at most.

## Always check

- Every account-owned query goes through `Current.account` or `Current.membership` associations.
- New controllers and MCP tools have a cross-account access test.
- Conventions in AGENTS.md: generators, `bundle add`, vanilla Rails, traits in concerns, no service objects, named constants instead of literals, route helpers for URLs.
- The milestone's "Done when" in the current plan's build-tasks file (see `docs/plans/ROADMAP.md`) is actually met, with evidence in the commit or the thread.

## Keep it quiet

- At most five Nits per review.
- Skip `Gemfile.lock`, `package-lock.json`, `db/schema.rb` and generated files.
- Every finding cites a file and line and says what breaks. No style-only findings.
- Fix real bugs and push; report findings you don't fix in the review thread. Skip nits that aren't worth a commit.
