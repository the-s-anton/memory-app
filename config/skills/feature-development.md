---
description: Build a feature end to end, from the ask to a tested change. Use when asked to implement, add or build something in a codebase.
category: coding
---
# Feature development

## Understand the ask

1. Search memory for the project, the people involved and any earlier decisions about this feature. Note the team's conventions for branches, commits, tests and where work is published.
2. Restate the goal in one sentence and say what "done" means. If something would change the scope, ask once; otherwise state your assumption and continue.

## Plan

1. Read the code that owns this behavior, its callers and its tests before editing.
2. Pick the smallest change that fits the existing patterns. Avoid new layers or dependencies unless the task needs them.

## Build

1. Write a failing test for the new behavior and run it.
2. Implement until it passes, then run the wider checks the project uses (formatter, linter, full test suite).
3. Try the feature the way a user would, not only through tests.

## Hand over

- Say what changed, how you verified it, and what is still unverified.
- Follow the team's publication rule from memory (pull request or direct push).
- Offer to save new decisions or conventions to memory.
