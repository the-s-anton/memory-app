# Architecture and ownership

Read this once on first orientation, then inspect only the relevant owner and callers.

| Entry point or responsibility | Owner | Verification |
| --- | --- | --- |
| Homepage and health | `config/routes.rb`, `app/controllers/home_controller.rb`, `app/views/home/` | `test/integration/account_access_test.rb`; browser QA |
| Persisted business behavior | `app/models/` | `test/models/`; no speculative domain models |
| Sign-in and sign-up | `MagicLink`, `SessionsController` (email form, sign-out), `Sessions::MagicLinksController` (the emailed link), `Authentication` concern, `MagicLinkMailer` | `test/models/magic_link_test.rb`, controller tests, `test/system/accounts_test.rb` |
| Accounts and membership | `Account`, `Membership`, `User#build_owned_account`; `AccountScoped` sets `Current.membership` from `/accounts/:account_id` through the signed-in user's memberships (404 otherwise). Invitations: `Account::Invitation` (owners only, non-personal accounts, one-time link that expires 7 days after it was last sent (`sent_at`; resending restarts it) and adds a `member` only after the invitee signs in or up by magic link as the invited address; the link itself never starts a session), `Accounts::InvitationsController`, `Accounts::Invitations::DeliveriesController` (resend), `InvitationAcceptancesController`, `Account::InvitationMailer`. Removal is soft: `Membership#remove` sets `removed_at` so authored memories and changes stay attributed; `Account#memberships`/`User#memberships` and both MCP controllers read only active ones (`all_memberships` for teardown); owners remove others (`Accounts::MembershipsController`), anyone leaves (`Accounts::DeparturesController`), never the last owner. Deleting a shared account (owners, typed name, `Accounts::DeletionsController`) is `Account#purge_later` (`Account::Deletable`): `deleted_at`, every membership removed and invitations dropped at once, then `Account::PurgeJob` destroys it with its account-bound OAuth grants and tokens; nightly maintenance skips deleted accounts (`Account.active`). Sign-in addresses: `User::EmailAddress` (every address, globally unique; `users.email_address` is the primary one, held to the person's own addresses by a deferred composite foreign key), `User.with_email_address` (sign-in, invitations), `User::EmailVerification` (emailed link, only usable signed in as the requester, `EmailAddressVerificationsController`), `User::Mergeable` (merge another login once its address is verified; refused while both share an account). Connected assistants: `User::Connections` lists clients with a live token (unexpired, or holding a refresh token) and `last_used_at` (stamped by `McpEndpoint` at most once a minute); `User#disconnect` revokes the client's tokens and grants (`Accounts::Settings::ConnectionsController`). A person-wide connection reaches the accounts in its `OAuth::AccountChoice` (ticked at consent, editable in Settings > Assistants), or all of them, now and later, without one (`User#memberships_reached_by`). Settings (`SettingsPage` concern, `settings_sections`): Account (`Accounts::SettingsController`, rename, leave), then Members, Assistants, Data (download via `Account#memories_zip`, `Accounts::DownloadsController`) and Profile under `Accounts::Settings::*` | `test/integration/account_access_test.rb`, `test/integration/invited_member_test.rb`, `test/models/account/invitation_test.rb`, `test/models/membership_test.rb` |
| Assistant onboarding | Public Markdown an assistant reads: `/setup.md` (`Assistants::SetupsController`: add the connector per client, standing instructions, check, then seed a new account by asking what it's for) and `/guide.md` (`Assistants::GuidesController`: when to search, what to save, citing; embeds `MemoryAssistantPrompt::TEXT`). The one-line starter prompt is `assistants/_prompt.text.erb` (names the account and whether it's personal or a team's). Until `Account#onboarded_at` is set by its first page (`Memory` after_create calls `Account#onboard`), `Accounts::OverviewsController` renders the React onboarding page (`pages/accounts/onboarding.tsx`: pick your assistant, its own steps, the starter prompt, a live "Connected" state from `User#connect_assistant`), which turns into the dashboard on the live refresh. Markdown views are not HTML-escaped (`config/initializers/markdown_templates.rb`). Agents use memory when a short rule sits beside each message, not only in the server instructions (GBrain's harness evals: 1 in 100 with the server registered alone, 92 in 100 with a standing rule), so `MemoryAssistantPrompt.turn_rule` is printed before every message by a `UserPromptSubmit` hook: in our Claude Code plugin (`ClaudeCodePlugin`, served as `/claude-code/marketplace.json` plus a deterministic `/claude-code/plugin.zip` archive checked by sha256; bump `VERSION` when its files change) and in the Codex/older-Claude-Code hook `/setup.md` has the agent install. Chat apps get the standing instructions to paste (onboarding step 3) | `test/controllers/assistants/`, `test/controllers/home_controller_test.rb`, `test/system/accounts_test.rb` |
| Privacy page | `PrivacyPoliciesController`, subprocessors in `config.x.subprocessors` (`config/initializers/app_settings.rb`) | `test/controllers/privacy_policies_controller_test.rb` |
| Memory pages | `Memory` with traits in `app/models/concerns/memory/`: `Markdown` (frontmatter, slug, summary, digest), `Linkable` (`Memory::Link` parsed from `[[slug]]`), `Versionable` (`Memory::Version` snapshot before every change; `Memory#history` pairs each with its diff for the read-only History dialog), `Embeddable` (`Memories::EmbedJob` after commit re-chunks the page into `Memory::Chunk` rows and embeds only new chunk text), search in `Memory::Search` (keyword, rare-word and chunk arms fused by RRF, then `Memory::Search::Reranker` via `MemoryRerankerAgent`); retrieval quality is measured by `test/evals/retrieval_eval.rb`; `MemoriesController` (read-only: index and show; people never write memory on the web, only assistants over MCP) | `test/models/memory_test.rb`, `test/models/memory/`, controller tests, `test/system/memories_test.rb` |
| Primary keys | UUIDv7 assigned on create by `config/initializers/uuid_primary_keys.rb`; generators default to uuid | `test/models/user_test.rb` |
| HTTP translation and authorization | `app/controllers/`; account pages include `AccountScoped` | Controller/integration tests |
| Browser behavior and presentation | `app/views/`, `app/javascript/controllers/`, `app/assets/tailwind/` | Browser/system tests, desktop and mobile review |
| Retryable asynchronous work | `app/jobs/`, `config/queue.yml`, `bin/jobs` | Job tests; separate production worker rehearsal |
| AI model calls | `ApplicationAgent` and its agents (`MemoryWriterAgent`, `MemoryMergerAgent`, `MemoryRerankerAgent`), the RubyLLM model registry (`ruby_llm_models`). The in-app chat was removed on 2026-12-01; memory is reached through MCP only | `test/models/memory/`; [AI guide](ai-applications.md) |
| Email | `app/mailers/`, `lib/twilio_email/delivery.rb` (production delivery), `lib/tasks/development.rake` | Mailer tests/previews; `bin/rails dev:email` locally |
| Runtime settings | `config/initializers/app_settings.rb`, `config/environments/` | `test/production_settings_test.rb` |
| File uploads | `config/storage.yml`, Active Storage tables | Integration tests once a product upload flow exists |
| Database/schema | `db/migrate/`, `db/schema.rb`, `config/database.yml` | Disposable database preparation and focused behavior tests |
| Clone identity | `bin/rename` | `test/rename_test.rb` |
| Agent environment diagnosis | `bin/doctor` | `test/doctor_test.rb`; actual boot and database probe |
| Gates | `config/ci.rb` | `bin/ci`, run locally (no hosted CI) |

## Runtime boundaries

A browser reaches the Rails/Puma web process through Thruster in production.
Controllers call the owning records and render React pages through Inertia (public
pages stay ERB with Stimulus); Vite compiles strict TypeScript, React and Tailwind; Propshaft serves other Rails assets.
PostgreSQL holds application and Solid adapter tables.

Development uses all three Solid adapters, a separate bin/jobs worker and Letter
Opener. Test uses test
job/mail adapters and WebMock. Production uses a separate Solid Queue worker,
Twilio Email and optional S3-compatible uploads. Production-only behavior needs a rehearsal;
a test adapter does not establish worker or provider success.

External IO belongs behind a concrete adapter only when that integration exists.
Keep transport details out of persisted models; do not create generic service,
repository or event-bus layers in anticipation of future features.

## Keeping this map useful

When a new durable boundary, domain owner or runtime process appears, update its
row and owning topic doc in the same change. Link an accepted decision from
[plans](plans/README.md) when the rationale is not obvious from code. Do not list
every class or duplicate generated routes/schema. Current code outranks this map.
