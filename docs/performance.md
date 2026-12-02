# Query and runtime performance

Keep the conventional Rails monolith fast by controlling actual work, not by adding
infrastructure. A gem list or a counter-cache column is not performance evidence.
Before optimizing, identify the request/job, representative data volume and current
query count, latency and allocations. Report environment, sample size and cold/warm
behavior. Never describe a flow as fast without measurements.

## Reads and associations

- Fix N+1 queries at the relation owner using includes/preload, or eager_load when
  the join is actually required. Select only fields needed for large read paths.
  Do not preload every association globally or load large unused collections.
- Use exists? for existence, pluck/pick for scalar reads and SQL aggregation for
  grouped values. Understand size (loaded association/counter-aware), count
  (database query) and length (loads records); choose by the data already needed.
- When a product introduces pagination, use Pagy for visible collections with stable ordering (including a unique tie-breaker)
  and server-owned, bounded page sizes. Paginate the relation before loading records
  or associations. Use `:countless` for growing activity histories when an exact total
  is unnecessary; use existing counter caches for unfiltered collections when available.
  Pagy is not installed in this starter. Once added, MCP list tools use the same boundary, with count-free pages and explicit next-page
  metadata. Do not duplicate offset/limit pagination arithmetic.
- Fixed-size previews, autocomplete suggestions and aggregate charts are intentionally
  bounded rather than paginated; provide a full list/search when records need to be
  reachable. Use find_each/in_batches for background processing. Do not materialize an
  unbounded table in Ruby to select a page.
- Index real foreign-key, filter, join and ordering paths. Use EXPLAIN on a
  representative query before adding composite/partial indexes. Each index costs
  writes and space. Do not add indexes or denormalized columns speculatively.
- Use strict_loading on a relation where an explicit loading contract is useful;
  do not enable it globally merely to force eager loading everywhere.

## Counter caches

Use Rails counter_cache on belongs_to when a frequently displayed, unfiltered
association count otherwise causes repeated COUNT queries. Define the integer
column with default: 0, null: false and use the association's cached size.
Do not add counters to every has_many. A filtered aggregate is not automatically
the same as the association's total count.

For existing records, stage the rollout: add the column, keep writes updating it
with counter_cache: { active: false }, backfill in bounded batches with a strategy
that accounts for concurrent writes, verify counts, then enable cached reads.
An unlocked COUNT followed by UPDATE can overwrite a concurrent increment.
Choose an appropriate lock/maintenance window or reconciliation strategy for the
actual write pattern; do not assert that a generic backfill is concurrency-safe.

Account for create, destroy, reassignment, soft deletion, bulk insert/delete and
update_all paths. Bulk SQL can bypass lifecycle callbacks. Centralize those writes
or update/reconcile counters explicitly. Prefer native counters/reset_counters
over hand-written increment/decrement callbacks. Test our lifecycle and bypass
decisions, including a concurrency regression when it changes correctness; do not
test Active Record's counter-cache implementation.

## Bullet

config/initializers/bullet.rb enables N+1, unused eager-loading and counter-cache
detectors in development/test. It logs findings to Rails and log/bullet.log, and
raises in tests: request tests through its middleware, and every other test (models, jobs,
MCP tools called directly) through `Bullet.start_request` in test/test_helper.rb. Browser alerts, console notifications, footers and HTML injection
are explicitly disabled. Development findings remain in the logs; test findings
fail the exercised flow. Exercise the real request with representative collections so the
detector can see the access pattern.

Do not silence warnings to get CI green. An unavoidable false positive needs a
narrow safelist entry with the query and reason, not a global disable. A warning
to consider a counter cache still requires checking the actual count semantics.
For a job/console investigation, use Bullet.profile around the bounded operation;
the HTTP middleware cannot observe an unexecuted job.

## Other caches and concurrency

Use Rails.cache/fragment caching only for expensive repeated work with clear keys,
invalidation and retention. Include tenant/authorization context where results
depend on it. Avoid caching secrets or incorrect results to hide slow queries.
Prefer cache_key_with_version and native Rails expiration over parallel custom
cache bookkeeping.

Keep SQL transactions short and external network calls outside them. Batch
provider calls only when supported; enforce timeouts and bounded concurrency.
Put slow work in durable jobs when the user flow permits asynchronous completion.
Do not add Redis, a vector store or another service without measured need.

Review query counts and growth with collection size. For a performance fix, keep
a focused query-budget regression or benchmark that catches the observed issue.
Avoid fragile wall-clock assertions on shared CI; compare realistic workload
measurements separately.

Sources: [Rails counter caches](https://guides.rubyonrails.org/association_basics.html#counter-cache),
[Rails querying](https://guides.rubyonrails.org/active_record_querying.html),
[Bullet configuration](https://github.com/flyerhzm/bullet#configuration).

Pagination API: [Pagy paginators](https://ddnexus.github.io/pagy/toolbox/paginators/)
and [countless pagination](https://ddnexus.github.io/pagy/toolbox/paginators/countless/).

For AI admission, quotas, worker concurrency and context budgets, see
[AI applications](ai-applications.md). These need measurements beyond SQL query counts.
