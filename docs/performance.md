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

## N+1 detection (Prosopite)

config/initializers/prosopite.rb enables Prosopite in development and test. It reports any
SELECT that repeats with the same fingerprint (pg_query) from the same call stack in one
scan, so it also catches `find`, `find_by`, `exists?`, `count` and `pluck` in loops, which
association trackers such as Bullet miss. It doesn't flag unused eager loading; review
`includes` by hand. Findings go to the Rails log and log/prosopite.log.

- Development: the Rack middleware scans each request.
- Tests: every test is a scan and raises on an N+1 (test/test_helper.rb). Each integration
  request is a scan of its own, and `unit_of_work { }` makes any block one, for tests that
  repeat a unit (create several pages, submit several changes, run upkeep twice): repeating
  a unit isn't an N+1, a query repeated inside one is. The system tests' app server is
  scanned per request by the middleware.
- Only stacks through app/ or lib/ count, so a loop in a test's own assertions isn't one.

Fix an N+1 on the owning record: preload, batch into one query (`exact_match(*names)`,
`Memory::Search#terms_of`) or use a counter cache. Do not silence findings to get CI green.
Work that is per item by design gets a narrow `allow_stack_paths` entry naming the method
and why (Memory::Maintenance#check: one neighbour search and model call per pair).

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
[Prosopite](https://github.com/charkost/prosopite).

Pagination API: [Pagy paginators](https://ddnexus.github.io/pagy/toolbox/paginators/)
and [countless pagination](https://ddnexus.github.io/pagy/toolbox/paginators/countless/).

For AI admission, quotas, worker concurrency and context budgets, see
[AI applications](ai-applications.md). These need measurements beyond SQL query counts.
