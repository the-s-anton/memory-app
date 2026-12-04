# Fly production runbook

Production is the Fly app `memory-app-test` in `iad`, serving `app.jolts.xyz` (Anton,
2026-12-02: the test app became production; Fly apps can't be renamed). Nothing deploys
automatically; every production deploy and every change that costs money needs Anton's OK.
There is no separate staging app; live evals that create throwaway accounts now run
against production, so run them only with his OK and let them clean up.

## Database and processes

Use Fly Managed Postgres in the same region, with pgvector 0.8 or later (migrations
refuse older versions). Create/attach using the current
`fly mpg create` and `fly mpg attach` prompts (verify `--help` on the installed CLI).
Attach the app to set DATABASE_URL as a secret. Retain the provider's supplied TLS
and connection options. Use a direct database endpoint for migrations when a
transaction-pooling endpoint cannot support required session/DDL behavior.

The starter uses one PostgreSQL database, with native Solid tables in public and
ordinary committed migrations. This avoids requiring CREATE DATABASE privileges
on a managed runtime role. Queue/Cache/Cable can move to separate databases later
when isolation or measured load justifies it. Follow each adapter's migration guide.

Fly runs `bin/rails db:prepare` once as release_command before rollout. The Docker
entrypoint does not independently run migrations on every web/worker boot.
The web process uses Thruster on port 8080 in front of Puma; worker runs bin/jobs.
Keep at least one worker running; HTTP auto-start does not wake a stopped worker.
After creation run `fly scale count web=2 worker=1 -a memory-app-test` and inspect status.
Two always-on 1GB web machines with rolling deploys keep the app up through deploys and
single-machine restarts; the worker restarts whenever its process exits. Queued jobs
wait out a worker restart, so one worker is enough at this size.

Budget database connections across web processes, job processes, scheduler and
console/release operations. Default pool is 5 per process; worker threads are 3.
Do not raise concurrency without checking the database's connection cap.

## Runtime secrets

Set via Fly secrets or an approved secret manager; do not paste values into logs:

- DATABASE_URL: attached PostgreSQL URL.
- SECRET_KEY_BASE: generate a unique value per app with `bin/rails secret`.
- APP_HOST: hostname only, such as app-name.fly.dev. Links and emails use it.
- APP_HOST_ALIASES (optional): comma-separated hostnames that are also served, such as the
  old host after a domain move, so connectors already set up there keep working. Each
  host answers with its own URLs (OAuth issuer, MCP resource), so a client stays on the
  host it started on.
- SITE_HOST (optional): the bare domain that serves the public marketing pages, such as
  example.com. It answers `/`, `/privacy` and `/terms`, and moves every other path to the same
  path on APP_HOST, where sign-in and connectors live; APP_HOST's own `/` then goes to sign-in
  (or the dashboard), and its `/privacy` and `/terms` move to SITE_HOST. Unset, APP_HOST serves the home page. Its DNS and TLS certificate point at
  the same Fly app as APP_HOST.
- LEGAL_OPERATOR and GOVERNING_LAW (optional): the person or company that runs the service and
  the place whose law governs the terms (for example "the State of Delaware, United States").
  The legal pages name them once set. SUPPORT_EMAIL adds the contact section.
- MAILER_FROM: sending address verified with your mail provider, such as
  noreply@your-domain. The sender name is always the brand (`config.x.product_name`).
- TWILIO_API_KEY_SID, TWILIO_API_KEY_SECRET: a Twilio API key (`SK...` and its secret) for
  Twilio Email (Anton, 2026-12-01), sent by `TwilioEmail::Delivery` to comms.twilio.com.
  Twilio Email has no SMTP relay. MAILER_FROM must be on a domain set up for sending in
  Twilio, and Twilio renders the HTML and text as Liquid templates.
- OPENAI_API_KEY: embeddings, the write verifier, nightly maintenance and chat. Optional
  AI_MODEL picks another chat model (with ANTHROPIC_API_KEY for a Claude model); a new
  provider must also be added to `config.x.subprocessors` for the privacy page.

- SENTRY_DSN (optional): turns on error reports from web requests and jobs
  (config/initializers/sentry.rb) and lists Sentry on the privacy page. No request bodies,
  cookies, IPs or emails are sent. Without it, nothing is reported anywhere but the logs.

- SUPPORT_EMAIL (optional): a contact address shown on /privacy and /terms for questions
  and login deletion requests.

Production boot fails if the required ones are missing or APP_HOST is malformed. Asset builds
use SECRET_KEY_BASE_DUMMY and do not require runtime secrets. This flag must never
be set on a deployed service. No RAILS_MASTER_KEY is required by the template.

Before enabling Active Storage uploads configure S3_BUCKET, AWS_REGION,
AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY (or replace the adapter with your
provider's supported configuration). Production never stores uploads on ephemeral
machine disk. Set bucket policies, CORS and lifecycle rules for the actual product.

## Authorized deploy and acceptance

```sh
fly deploy --remote-only -a memory-app-test
fly status -a memory-app-test
fly checks list -a memory-app-test
fly logs -a memory-app-test
```

Request https://memory-app-test/up, then exercise a real page, database write, queued job
and email to an authorized test recipient. /up is web process liveness only.

## Promoting the former test app (2026-12-02)

What memory-app-test needed beyond the test setup, each with Anton's OK where it costs money
or touches production:

1. Database to Basic (point-in-time restore, pooling, no idle pause): fork the Developer
   cluster into a Basic one, then point the app at it in a short quiet window.
   ```sh
   fly mpg fork zp2wjrem85zodn4q --plan Basic --name memory-prod-db
   fly mpg status                      # wait for ready; enable vector, pg_trgm, unaccent if absent
   fly secrets set -a memory-app-test DATABASE_URL=<fork direct URL>
   ```
   Writes between the fork and the switch are lost, so do it before users or in a quiet
   window. Keep the old cluster a week, then `fly mpg destroy` it.
2. Decide whether test data stays (eval accounts, throwaway pages) or the database starts
   empty: drop all tables via `bin/rails runner` and deploy (db:prepare reloads the schema).
3. A production OpenAI project and key with a monthly hard budget; `fly secrets set
   OPENAI_API_KEY=...`.
4. `SENTRY_DSN`, `SUPPORT_EMAIL`; an uptime monitor on `/up` and `/up/jobs`.
5. Drop `APP_HOST_ALIASES` (memory-app-test.fly.dev) once no connector uses it, so
   connector URLs live only on app.jolts.xyz.

## Monitoring

- **Uptime:** an external monitor checks `https://APP_HOST/up` (web) and
  `https://APP_HOST/up/jobs` every minute. `/up/jobs` answers 503 when no Solid Queue
  worker has sent a heartbeat within its alive threshold (5 minutes), which is the only
  signal that the worker is down: Fly checks HTTP services only. Its JSON also counts jobs
  that failed for good (`failed_jobs`).
- **Errors:** SENTRY_DSN above. Jobs report only their final failure, not each retry.
- **Logs:** `fly logs -a memory-app-test`, tagged with the request id. Search words, tokens and
  memory text are filtered (config/initializers/filter_parameter_logging.rb).
- **Failed jobs:** `SolidQueue::FailedExecution` holds the error of each job that ran out
  of retries; retry one with `SolidQueue::FailedExecution.find(id).retry` in a console.
- **Spend:** each person's assistants have a daily allowance (`Account::UsageDay::DAILY_LIMITS`).
  Set a monthly budget with a hard limit on the OpenAI project as the backstop.

## Backups and restore

Fly Managed Postgres backs every cluster up automatically (hourly incremental, daily full,
kept for about ten days, per Fly). Basic and larger plans add point-in-time restore;
Developer has a daily full backup only, so production uses Basic or larger.
A restore always creates a **new** cluster and leaves the source unchanged.

Restore drill (before launch, then quarterly; never over the live database):

```sh
fly mpg backup list CLUSTER_ID --all
fly mpg restore CLUSTER_ID --pitr-time 2026-12-01T12:00:00Z --name memory-restore-drill
fly mpg status                       # wait for the new cluster
# Point a one-off console at the restored cluster and check counts, then destroy it:
fly console -a memory-app-test --vm-memory 1024 \
  -e DATABASE_URL=RESTORED_URL -C "bin/rails runner 'p [Account.count, Memory.count]'"
fly mpg destroy RESTORED_CLUSTER_ID
```

Recovering production from a bad write or migration: restore to a time just before it
into a new cluster, check it as above, then `fly secrets set DATABASE_URL=...` (direct
host) to point the app at it; Fly restarts the machines. Expect writes since that time
to be lost. App rollback (`fly deploy --image <previous image>` from `fly releases`)
does not reverse schema or data migrations; keep migrations backward compatible.

Fly resources, live email acceptance, backups, load capacity and hosted operation
are deployment acceptance tasks. Local checks cannot prove them.

## Repository publication

For explicitly authorized maintainer work, push the verified candidate directly to
main; do not create a PR unless requested. Administrators can publish directly.
Non-administrator changes retain required verify/image checks. Force pushes and
branch deletion remain disabled. Run local gates before pushing and inspect the
remote revision and hosted results afterward. Direct publication does not establish
hosted CI or Linux image success when Actions cannot run.

Change repository protection only with explicit user authorization. Do not treat a
release skill as permission to change access controls. Deployment remains a separate
authorized action. This repository does not deploy automatically on push.

GitHub templates copy files, not repository settings. Each cloned app needs its own
publication policy and working Actions billing/capacity. Dependency update bots may
propose updates; agents must not silently merge them or disable dependency upkeep.

## Frontend image build

Docker copies pinned Node into the temporary build stage, runs npm ci and Rails
assets:precompile, then removes node_modules. The final image runs Ruby, Thruster
and compiled Vite assets without a Node server. Run the production image check
when Docker or hosted Actions is available; local asset compilation is narrower
evidence. See [frontend](frontend.md) for the single build pipeline.
