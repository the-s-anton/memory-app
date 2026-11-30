# Architecture and ownership

Read this once on first orientation, then inspect only the relevant owner and callers.
This starter has no business domain, authentication or account schema yet.

| Entry point or responsibility | Owner | Verification |
| --- | --- | --- |
| Homepage and health | `config/routes.rb`, `app/controllers/home_controller.rb`, `app/views/home/` | test/system/frontends_test.rb; browser QA |
| Persisted business behavior | `app/models/`; no product domain yet | `test/models/`; no speculative domain models |
| HTTP translation and authorization | `app/controllers/` | Controller/integration tests; define ownership when auth is introduced |
| Browser behavior and presentation | `app/views/`, `app/javascript/controllers/`, `app/assets/tailwind/` | Browser/system tests, desktop and mobile review |
| Retryable asynchronous work | `app/jobs/`, `config/queue.yml`, `bin/jobs` | Job tests; separate production worker rehearsal |
| AI conversations and attempts | `Chat`, `Message`, `ApplicationAgent`, `Chats::ReplyJob`, RubyLLM support tables | Persisted tool round trip and retry tests; [AI guide](ai-applications.md) |
| Email | `app/mailers/`, `lib/tasks/development.rake` | Mailer tests/previews; `bin/rails dev:email` locally |
| Runtime settings | `config/initializers/app_settings.rb`, `config/environments/` | `test/production_settings_test.rb` |
| File uploads | `config/storage.yml`, Active Storage tables | Integration tests once a product upload flow exists |
| Database/schema | `db/migrate/`, `db/schema.rb`, `config/database.yml` | Disposable database preparation and focused behavior tests |
| Clone identity | `bin/rename` | `test/rename_test.rb` |
| Agent environment diagnosis | `bin/doctor` | `test/doctor_test.rb`; actual boot and database probe |
| Gates | `config/ci.rb`, `.github/workflows/ci.yml` | `bin/ci`, hosted verify and image jobs |

## Runtime boundaries

A browser reaches the Rails/Puma web process through Thruster in production.
Controllers call the owning records. Hotwire uses server-rendered HTML and Stimulus;
Vite compiles strict TypeScript and Tailwind; Propshaft serves other Rails assets.
PostgreSQL holds application and Solid adapter tables.

Development uses all three Solid adapters, a separate bin/jobs worker and Letter
Opener. Test uses test
job/mail adapters and WebMock. Production uses a separate Solid Queue worker,
SMTP and optional S3-compatible uploads. Production-only behavior needs a rehearsal;
a test adapter does not establish worker or provider success.

External IO belongs behind a concrete adapter only when that integration exists.
Keep transport details out of persisted models; do not create generic service,
repository or event-bus layers in anticipation of future features.

## Keeping this map useful

When a new durable boundary, domain owner or runtime process appears, update its
row and owning topic doc in the same change. Link an accepted decision from
[plans](plans/README.md) when the rationale is not obvious from code. Do not list
every class or duplicate generated routes/schema. Current code outranks this map.
