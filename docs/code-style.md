# Code style and ownership

This app follows vanilla Rails as practiced by 37signals ([Vanilla Rails is plenty](https://dev.37signals.com/vanilla-rails-is-plenty/),
[Good concerns](https://dev.37signals.com/good-concerns/)). Strict TypeScript for
Stimulus controllers is the one deliberate departure. This document wins over older notes and dated evidence.

## Formatting

RuboCop Rails Omakase plus the repository `.rubocop.yml`: double quotes, 100-column limit
(URIs/qualified names excepted), fixed continuation indentation, one item per line in multiline
calls/arrays/hashes, do/end for multiline blocks. `bin/format path ...` applies safe corrections
to the selected Ruby files. It also runs `npm run format` for the configured frontend files.
CI runs `bin/rubocop` in check-only mode. TypeScript/CSS use Biome
(`npm run format` to fix, `npm run lint` to check).
Generated `db/schema.rb` is never formatted or hand-edited.

## Persistence boundaries

A model needs a concrete persisted responsibility: a business lifecycle, a relationship,
or an aggregate used by the product. Keep request outcomes on an existing operation record when it owns that lifecycle.
Operational diagnostics belong in structured application logs; do not add tables solely
to mirror rejected requests or log messages. Durable audit history is a separate
responsibility when actor, operation and outcome must survive resource deletion.
Store the minimum metadata needed; do not duplicate payloads or credentials.
Shared behavior belongs in the owning record's concerns, not another persisted layer.

## Declaration order

Every Ruby class and concern in `app/` reads in the same order, so any file can be scanned the
same way. Omit empty groups; one blank line between groups; no section comments. RuboCop
`Layout/ClassStructure` enforces it for class bodies (`.rubocop.yml`); apply the same order
inside a concern's `included do` block by review.

| # | Group | Examples |
| --- | --- | --- |
| 1 | Module inclusion | `include Closeable, Stageable`, `extend` |
| 2 | Constants and nested errors | `STATUSES = {...}.freeze`, `Denied = Class.new(StandardError)` |
| 3 | Enums | `enum :status, STATUSES, validate: true` |
| 4 | Attributes | `attribute`, `attr_readonly`, `encrypts`, `normalizes`, `has_secure_password`, `has_one_attached` |
| 5 | `belongs_to` | |
| 6 | `has_one` | |
| 7 | `has_many` | |
| 8 | Validations | `validates`, `validate` |
| 9 | Scopes | `scope :active, -> { ... }` |
| 10 | Callbacks | `before_validation` … `after_commit` |
| 11 | Job macros | `queue_as`, `retry_on`, `discard_on`, `limits_concurrency` |
| 12 | Request macros | `allow_unauthenticated_access`, `rate_limit`, `before_action`, `helper_method` |
| 13 | `rescue_from` | |
| 14 | Delegations | `delegate :name, to: :firm` |
| 15 | Class methods | `def self.invite(...)` |
| 16 | `initialize` | plain objects only |
| 17 | Public instance methods | lifecycle order; controllers: `index show new create edit update destroy` |
| 18 | `private` | loaders (`set_matter`), params (`matter_params`), helpers in first-call order |

A concern: `extend ActiveSupport::Concern`, then `included do` (groups 1–14), `class_methods do`
(group 15), public methods, private methods.

```ruby
class Matter < ApplicationRecord
  include Closeable, Stageable

  STATUSES = { open: "open", closed: "closed" }.freeze

  enum :status, STATUSES, default: :open, validate: true

  belongs_to :firm

  has_many :memberships, dependent: :destroy

  validates :name, presence: true

  scope :recent_first, -> { order(created_at: :desc) }

  delegate :name, to: :firm, prefix: true
end
```

```ruby
class Matters::ClosuresController < ApplicationController
  before_action :set_matter

  def create
    @matter.close(by: Current.user)
    redirect_to @matter
  end

  private

  def set_matter
    @matter = Current.user.matters.find(params[:matter_id])
  end
end
```

Routes (`config/routes.rb`): top-level singular `resource`s, then `resources` alphabetically
with nested sub-resources inside their parent block; `namespace` blocks (`platform`, `api`)
last; health and framework routes at the end. Use `resources ... only:` and `module:` for
sub-resource controllers, never `member`/`collection` verbs for new work.

## Names

- Records are singular domain nouns (`Matter`), resource controllers are plural
  (`MattersController`), framework components carry their suffix (`Matter::ExportJob`,
  `MatterMailer`).
- Methods use concrete verbs and domain predicates: `matter.close`, `document.publish!`,
  `matter.closed?`. `!` marks the raising variant of an existing method, not every mutator.
  Query methods return values; predicates return booleans.
- Avoid `process`, `handle`, `manager`, `helper`, `data`, `info`, `obj`, `result`, `execute`,
  `service`. Prefer `recipient_email` to `email_str`.
- Keyword arguments for several optional or easily confused values.
- Comments explain non-obvious constraints or rationale, never syntax.


### File and class suffixes

| Directory | File | Class |
| --- | --- | --- |
| `app/models` | `matter.rb`, `matter/membership.rb`, `concerns/matter/closeable.rb` | `Matter`, `Matter::Membership`, `Matter::Closeable` |
| `app/controllers` | `matters_controller.rb`, `matters/closures_controller.rb` | `MattersController`, `Matters::ClosuresController` |
| `app/jobs` | `matters/archive_job.rb` or `archive_job.rb` | `Matters::ArchiveJob` |
| `app/mailers` | `matter_mailer.rb` | `MatterMailer` |
| `app/presenters` | `*_presenter.rb` | `…Presenter` |
| `app/channels` | `*_channel.rb` | `…Channel` |
| `test/` | mirrors `app/` + `_test.rb` | `MatterTest`, `Matters::ClosuresControllerTest` |

`bin/architecture` rejects a file without its suffix, a plural directory in `app/models`
and any file in `app/services`.

### MCP tools

Resource namespaces mirror ownership under app/tools. Use IndexTool for collections,
GetTool for one resource, and CreateTool, UpdateTool or DestroyTool for mutations.
Nested operations are resources: Matters::Documents::Settings::UpdateTool and
Matters::Documents::DestroyTool, not custom verb names.
File paths follow Zeitwerk: matters/documents/settings/update_tool.rb.
When implementing a shared ApplicationTool, derive a consistent public name from
the class, such as matters_documents_settings_update. The starter has no MCP server
or ApplicationTool yet. Update discovery, prompts, docs and integration callers
together when changing a resource contract; avoid unnecessary aliases. Public package
commands are a separate integration contract, not Rails MCP resource tools.

### Folder structure

```
app/models/matter.rb                record
app/models/matter/membership.rb     owned record  -> matter_memberships
app/models/concerns/matter/closeable.rb      trait concern of Matter
app/models/concerns/                shared concerns and namespaced record traits
app/controllers/matters_controller.rb
app/controllers/matters/            sub-resource controllers of matters
app/jobs/matters/archive_job.rb      jobs use plural resource namespaces
app/javascript/controllers/         Stimulus controllers (*_controller.ts)
```

## Namespaces

Follow Zeitwerk's path/constant mapping. Namespace by the domain owner, never by a technical
bucket (`Services::`, `Commands::`, `Managers::`, `Utils::`).

- A record owned by another lives under it: `app/models/matter/membership.rb` →
  `Matter::Membership` → table `matter_memberships`. Generate with
  `bin/rails g model Matter::Membership matter:references ...`.
- A record's concerns live under the standard concerns root: `app/models/concerns/matter/closeable.rb` → `Matter::Closeable`.
- Shared concerns (used by unrelated records) also live in `app/models/concerns/`.
- Plain Ruby domain objects with their own state still live under their owner, singular:
  `Matter::Chronology`. Never create plural model directories (`app/models/matters/`).
- Sub-resource controllers are namespaced by the parent resource, plural:
  `Matters::ClosuresController` in `app/controllers/matters/closures_controller.rb`.
- Never add `self.table_name`, custom inflections or `class_name:` gymnastics to fight a
  convention. A namespace module may set `table_name_prefix` (`Audit`, `Platform`).
- A bare constant resolves to the nearest namespace first: inside `Firm::DealType`,
  `Requirement` means `Firm::DealType::Requirement` when that exists. Write `::Requirement` for
  the top-level record; `zeitwerk:check` does not catch this. Never name a nested class after a
  core constant (`File`, `Data`, `Set`).

When authentication is introduced, resolve request identity in `Current`. Scope
workspace selection through the authenticated user's memberships. Choose URL-scoped
or session-scoped workspaces explicitly: session selection is shared across browser
tabs, so stale forms need a deliberate policy. Logout clears the authenticated
session and request identity. Machine credentials resolve their own authorized
scope independently of browser sessions. The examples below illustrate ownership;
this starter does not install authentication or account models.

## Concerns, not service objects

Behavior lives on the record whose business it is. Create children through the parent's
association and let the child handle its own lifecycle in its validations, callbacks and
methods; the parent only declares the association:

```ruby
class SubscriptionsController < ApplicationController
  def create
    Current.account.subscriptions.create!(subscription_params)
    redirect_to subscriptions_path
  end
end

class Account < ApplicationRecord
  has_many :subscriptions, dependent: :destroy
end

class Subscription < ApplicationRecord
  belongs_to :account

  validates :plan, presence: true

  after_create_commit :schedule_renewal

  def cancel(by:)
    update!(cancelled_at: Time.current, cancelled_by: by)
  end

  private

  def schedule_renewal
    Subscription::RenewalJob.set(wait_until: renews_at).perform_later(self)
  end
end
```

A state change is an intention-revealing verb on the record, owned by its trait concern and
called from a sub-resource controller (this is `Card::Closeable` from 37signals' open-source
[Fizzy](https://github.com/basecamp/fizzy)):

```ruby
class Cards::ClosuresController < ApplicationController
  include CardScoped

  def create
    @card.close
  end

  def destroy
    @card.reopen
  end
end

module Card::Closeable
  extend ActiveSupport::Concern

  included do
    has_one :closure, dependent: :destroy

    scope :closed, -> { joins(:closure) }
  end

  def close(user: Current.user)
    transaction do
      create_closure!(user: user)
      track_event :closed, creator: user
    end
  end
end
```

When a record grows, split it into concerns that each name one trait of that record
(`Card::Closeable`, `Subscription::Renewable`). A concern declares the associations, scopes and
callbacks its trait needs and exposes a small public API.

No `app/services`, interactors, `.call` command classes, form objects for ordinary forms, or
verb-named objects (`Matters::Close`). A plain Ruby object is right only when it models a real
domain concept with its own state (`Matter::Chronology`, a file parser, a provider client),
not as a place to park a procedure. No `Common`, `Utils`, `SharedMethods` or `BusinessLogic`
modules; do not extract a concern merely to shorten a file.

## Trust the data

Normalize and validate untrusted input once at its boundary: controller params
(`params.expect`), provider payloads, uploads, webhooks. After that, internal code trusts
canonical values backed by NOT NULL, foreign keys, validations and enums.

- No `&.`, `try`, `presence ||`, `blank?`/`nil?` guards or `rescue` around values the schema or
  a validation guarantees. A missing required association is a bug and should raise.
- Use `find`, `find_by!`, `create!`, `update!` where absence or failure is exceptional.
  Rescue only specific, expected exceptions at an I/O boundary and handle them deliberately.
- Do not re-coerce, re-strip or re-validate values that were already normalized.
- Defaults belong in the schema or the attribute declaration, not in `|| default` at call sites.

Three places still see nil legitimately; check them before removing a guard:

- `&.` does not short-circuit a chain: `nil&.import.selection` raises. After a nullable link,
  name it once (`item && item.import.selection`) or keep `&.` on every later link.
- Inside a validation method an association can be nil even when its column is NOT NULL,
  because validations run before the presence check.
- `new` forms present unsaved records, whose ids and timestamps are nil.

## Enums

Rails enums backed by string columns with an explicit frozen mapping:

```ruby
STATUSES = { draft: "draft", active: "active", archived: "archived" }.freeze
enum :status, STATUSES, default: :draft, validate: true
```

Never use PostgreSQL enum types (`create_enum`, `t.enum`). Keep persisted values equal to their enum names. Enum keys describe the domain, not a vendor. Expose transition methods (`matter.close`)
instead of accepting raw status params. Use a boolean only for a real permanent binary fact.

## Controllers

Resourceful routes and standard actions only. A verb that is not CRUD becomes a resource:
`POST /matters/:matter_id/closure` → `Matters::ClosuresController#create` →
`@matter.close`, not `MattersController#close`. Controllers authenticate, scope
lookups through the acting user's associations, permit params with `params.expect`, create or
change one record through its parent's association (or call one of its methods) and render or
redirect.
No business rules, transactions or multi-record orchestration in controllers. Controller concerns
hold request-layer behavior only (authentication, scoping, pagination). Code shared by sibling
controllers (`Matters::ClosuresController`, `Matters::ArchivesController`) goes in a scoping
concern (`MatterScoped`), not a base controller.

## Jobs and mail

Jobs take records or ids, call one public method on the owner and stay thin
(`Matters::ArchiveJob#perform(matter)` → `matter.archive`). Enqueue after commit when the job
reads the write. Document idempotency for external effects; never add blanket retries around
non-idempotent provider calls. Mailers render; the owning record decides when to send.

Distinguish pending, processing, completed, failed and deliberately skipped work when
those states exist in the domain. A successful job return must not leave work looking
queued when it will never run. Retry transient I/O failures with a bounded Active Job
policy after accounting for provider-library retries. Invalid input, unsupported
configuration and invalid structured output are terminal, not transient errors.
Keep lifecycle transitions on the record and retry scheduling on the job.

Treat AI output as external input. Validate it against the same structured schema
sent to the provider before promoting it to usable state. Derive field limits and
allowed values from their domain owners. Preserve the conversation for audit; reject
invalid output instead of coercing types, truncating text or discarding enum values.

## Security and external I/O

Keep CSRF, escaping, secure cookies and host authorization enabled. Authorize each
object/action, allowlist redirect destinations and bound uploads/imports. Use
parameter filtering for sensitive fields and never log secret payloads. Verify
webhook signatures before parsing trusted data, use timeouts on providers, and
test failure paths at those boundaries. Prefer Rails primitives over custom crypto.

Repository-owned Ruby bin scripts are included in the same formatting gate; the
framework default bin-directory exclusion does not hide custom tooling from CI.

## Application identity and URLs

Keep app identity and repeated product settings in named constants or a single
Rails configuration owner, never copied into views, mailers, controllers or
TypeScript. Brand name, support email and external links each have one source.
Deployment hosts, provider endpoints and sender addresses come from environment
configuration (secrets from credentials/environment), with safe local defaults.
Do not turn every literal, user-facing sentence or framework identifier into a
constant; centralize values whose meaning or change must stay consistent. Localize
copy with I18n when appropriate and interpolate the configured brand.

In this app the brand is `config.x.product_name` (config/initializers/app_settings.rb): page
titles, emails and their sender name, the Markdown guides, the MCP server name and React copy
(`shell.product_name`) all read it. External links live in the same file; the host comes from
APP_HOST through `default_url_options`. `test/hardcoded_values_test.rb` fails on a literal host
or the brand name in app/; write the common noun "memory" in lowercase or rephrase.

Always use named Rails route helpers for internal links, forms, redirects, mail
links and browser requests; use polymorphic helpers for resource-driven routes.
Use `_path` within the app and `_url` where an absolute URL is required. Pass
server-generated routes into TypeScript through Stimulus values, data attributes
or typed JSON. Never build paths with string interpolation, concatenate query
strings or duplicate Rails routes in JavaScript. Let helpers encode parameters.
Use asset helpers for asset URLs. External links belong in named configuration,
not Rails routes; validate untrusted destinations before redirecting. Static
health-check paths required by deployment tools stay in their owning configuration.

## One source of truth

### Business rules live once

Every business rule has exactly one owner: a model method, scope, predicate or constant on the
record whose business it is. Controllers, jobs, views, agents and TypeScript call it; they never
re-implement it. Before writing a condition, query or calculation, search for an existing one
(`rg -n "def .*manage" app/models`) and reuse or move it to its owner.

- Permission and eligibility checks are predicates on the record (`user.can_manage_matters?`),
  never repeated as `senior? || partner?` at call sites.
- Repeated queries become named scopes; repeated derived values become methods.
- The frontend never re-derives a rule from raw fields: the server renders the decided value
  (`matter.editable_by?(Current.user)`) into the view or a Stimulus value.

### Constants, not literals

Any value with meaning (limits, durations, thresholds, statuses, roles, brand, emails, domains)
is defined once as a named constant on its owner, an enum, or Rails configuration, and
referenced everywhere else. Enum keys, not raw status strings. Values the frontend needs come
from the server as Stimulus values, data attributes or a typed JSON payload; never copy a Ruby constant into TypeScript.
Secrets come from credentials or the environment. Domain code references neutral keys
(`provider_kind: :hosted`) and never branches on display labels.

### Routes come from Rails

Every internal URL is generated by a Rails route helper (`matter_path(matter)`,
`polymorphic_url`, `url_for`) — in controllers, mailers, models' messages, jobs and props.
TypeScript receives URLs through Stimulus values or data attributes (`data-closure-url-value`) and never builds
a path with string literals or template strings. No hardcoded `"/matters/..."` anywhere; let
helpers encode parameters. External URLs live in named configuration.

## Schema and migrations

Normalize meaning-preserving input once using Rails types and `normalizes` where
appropriate. Preserve significant zeros, Unicode and optional values. Do not
re-coerce trusted internal values or silently truncate data.

Fields with the same meaning share a normalizer. URL normalization may trim surrounding
whitespace, normalize scheme/host case and remove default ports through Ruby URI.
Preserve path, query and fragment semantics; do not guess protocols or reorder queries.
Invalid input reaches the record's validation rather than raising in the normalizer.
Lookups and writes use the same canonical representation.

Use validations for business rules and useful errors. Use NOT NULL, foreign keys
and unique indexes for required relational/concurrent integrity. Uniqueness
validation alone cannot prevent races. Avoid database rules duplicating ordinary
model validations. Keep transactions short; avoid network calls while holding locks.

Generate migrations with `bin/rails generate migration` or `generate model`.
Committed, applied migrations are append-only. Design rolling deployments with
expand/backfill/contract; do not make incompatible column removal and old-code
rollout simultaneous. Review indexes, lock duration, defaults and backfills.

### Enum storage

Application enums use explicit string mappings and string columns, with stable keys
shared by forms, public responses, aggregates and AI schemas. Derive related vocabularies
from one domain owner rather than maintaining parallel lists.

Enum declarations state their defaults explicitly, matching database defaults for
state fields. Required externally supplied facts (such as event kind or enquiry
audience) default to nil and remain invalid until supplied; do not manufacture
events or customer intent to satisfy a default.

Optional enum fields normalize empty form values to nil.

Rewriting an unreleased baseline requires explicit authorization and a documented
disposable-database reset. Project-specific reset instructions belong in development
documentation. Never infer permission to reset retained or deployed data.

Library-owned persistence (RubyLLM roles, provider statuses and operation types) follows
the installed library's schema and APIs. Do not replace vendor fields with application
enums or duplicate their lifecycle in wrapper models.


## Enforcement

`bin/rubocop` checks formatting and naming syntax; `bin/rails zeitwerk:check` checks constant
loading; `bin/architecture` checks file suffixes, plural model directories and service files. Declaration order, semantic names, concern quality and data trust require diff
review — never claim them from a green formatter.

Jobs, controllers, tools and agents use plural resource namespaces and their framework suffixes. Model namespaces remain singular. Do not add a tool or agent layer without actual behavior to own.

### Public identifiers

Choose a single public identifier contract before exposing records. A prefixed-ID
library is optional, not installed in this starter. If adopted, use lowercase
prefixes and one stable secret reference; route helpers, DOM/form keys, JSON and
CSV must all follow the same policy. Keep internal foreign keys ordinary.
Resolve public identifiers through authorized associations; obfuscation is never
authorization. Do not accept raw numeric IDs as an undocumented fallback.
Keep slug URLs where the resource's contract calls for them. Document rotation
and compatibility before changing identifier encoding.
