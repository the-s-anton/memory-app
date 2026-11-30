# Typed monolith setup

Status: complete; implementation and local acceptance verified.
Date: 2026-10-23. Owner: repository maintainer.

## Accepted outcome

A clone can install dependencies, prepare its own PostgreSQL databases and start a
working Rails monolith with a typed frontend. The maintainer selected Hotwire,
Vite and TypeScript, and authorized direct publication to main without new PRs.

## Architecture

Keep Rails 8.1.4 on Ruby 4.0.6, PostgreSQL and native Rails conventions. Replace
import maps and the standalone Tailwind Ruby build with Vite, strict TypeScript,
Hotwire and Tailwind's Vite plugin. Node 24.20.0 is pinned for development/builds;
the production runtime remains Ruby. Use one npm lock and no parallel frontend app.

Development runs Solid Queue, Cache and Cable in PostgreSQL with a separate worker
started by bin/dev. Test adapters remain native test adapters. Production keeps the
same Solid stack plus SMTP and optional S3 uploads. No Redis or speculative domain,
authentication, billing or property schema is introduced.

## Acceptance evidence

- Fresh clone renamed to ready_monolith_20261023; setup installed Ruby/npm dependencies,
  created independent development/test databases and built initial Vite assets.
- Full local CI passed after the pipeline change, including strict type checking,
  Biome, npm/gem audits, Brakeman, autoloading, application tests and production assets.
- The first browser regression captured the removed import-map hook failure:
  NameError for stale_when_importmap_changes. The old hook and pipeline were removed.
- Browser interaction verified compiled TypeScript controller registration, disclosure
  visibility, ARIA state and keyboard activation. A mobile regression first observed
  expected 390px / actual 413px, then passed with correct flex sizing and Tailwind
  view/helper tracking in the Vite cache inputs.
- bin/dev started Rails, Vite and the worker. A separately executed persisted job
  read/wrote shared Solid Cache data, and Solid Cable delivered a synthetic broadcast
  through its PostgreSQL adapter. The generated probe job exists only in the
  disposable rehearsal clone, outside the template.
- The actual Vite development flow ran at verified 1400px/390px with no horizontal
  overflow or severe browser console errors; screenshots were inspected.
- Discovery regressions prove missing root instructions and dangling client skill
  mirrors cannot silently pass the documentation gate.

## Boundaries and remaining external verification

The starter is locally accepted. Live SMTP/S3, managed backups and deployment need
an application's own resources. Hosted CI is blocked before jobs start by account
billing/capacity. Docker is unavailable locally, so Linux image execution is not
claimed. The Dockerfile builds locked frontend assets and removes Node dependencies
from the final runtime; validate its image when a runner is available.

Read [development](../development.md), [frontend](../frontend.md) and
[deployment](../deployment.md) for the maintained commands and ownership rules.
