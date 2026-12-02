# Development

Requirements: pinned Ruby and Node from mise.toml/version files, PostgreSQL with
pgvector 0.8 or later (iterative HNSW scans),
Bundler, npm, Git and Chrome/Chromium for system tests. No Redis.

1. Create a new repository using the GitHub template and clone it.
2. Run `mise install` and `mise exec -- bin/rename your_app` before database creation.
3. Optionally copy .env.example to .env for local overrides.
4. Run `mise exec -- bin/setup --skip-server`, then `mise exec -- bin/dev`.

Run `bin/doctor` to diagnose the selected Ruby/Node, dependencies and local boot/database
connection. It intentionally stops at a failed prerequisite; follow its remedy and
rerun. Before setup it may report an unprepared database. `--browser` additionally
requires Chrome/Chromium. Diagnostics suppress child output to protect secrets;
inspect local logs privately if the generic remedy is insufficient. It does not
create databases, apply migrations, validate production or contact external providers.

bin/setup installs dependencies and prepares databases idempotently. It does not
reset existing data. Use explicit disposable database names if testing resets.

Before launch the migrations were squashed on 2026-12-02 into one `create_<table>` migration
per table (or per library's table group), matching the final schema. A database migrated
before that needs a disposable reset: `bin/rails db:migrate:reset`. Never do this to retained
data; after launch, migrations are append-only.
bin/dev starts Rails, Vite (including Tailwind) and bin/jobs. A Rails server alone
does not start the frontend watcher or job worker. Setup builds initial development
assets; npm ci installs exactly the committed dependency lock.

If an agent shell reports Ruby 2.6 from a binstub even though mise selects the
pinned Ruby, its PATH may put /usr/bin ahead of mise. For that shell run
`export PATH="$(mise where ruby)/bin:$(mise where node)/bin:$PATH"`, verify `ruby -v`, then use the
documented bin commands. Do not change the app's Ruby version to accommodate a
misconfigured shell.

PostgreSQL uses the local OS role/socket by default. For TCP installs set PGHOST,
PGPORT, PGUSER and PGPASSWORD in .env. Rails automatically merges DATABASE_URL;
avoid putting it in .env unless you intentionally want one database override.
GitHub CI uses explicit disposable database names and credentials.

## Email

`bin/rails dev:email` sends a sample through Letter Opener, opening a new browser
tab. Local mail files live in tmp/letter_opener and are ignored by Git. On a
headless machine set BROWSER to your available opener or inspect that directory;
the mailer preview is at /rails/mailers/development_mailer/check. Never expose
development previews on a public server.

Development uses Solid Queue, Solid Cache and Solid Cable in the application
PostgreSQL database, with a separate bin/jobs process started by bin/dev. Queued
work survives web restarts. The sample email delivers synchronously for immediate
feedback. Tests use test mail/job/cable adapters; production uses the same Solid
adapters as development and delivers email through Twilio Email.

## Starting the real app

Replace the starter home with the first user workflow. Generate models/controllers,
write a failing behavior test and implement. Add authentication with Rails's
authentication generator when the app needs it; define account/tenant ownership
explicitly. Do not carry a speculative SaaS/billing/user schema into every clone.

No shared credential key is included. Prefer runtime environment secrets. If an app
needs encrypted credentials, generate its own with bin/rails credentials:edit and
store the key outside Git. Never reuse a template secret across apps.
