---
description: Review a pull request the way this team does. Use when asked to review a PR, a diff or a branch before it merges.
category: coding
---
# Pull request review

## Before you read the code

1. Search memory for this team's review conventions: the checklist, the ticket tracker and project, the chat channel where reviews are discussed, and anything the team said about this repository or area. Follow what memory says over the defaults below.
2. If memory names a ticket tracker (Jira, Linear, GitHub Issues), open the ticket the PR links to and note what it asked for. If memory names a channel, read the thread about this change when your tools reach it.
3. Read the PR description and the linked ticket. Write one sentence on what the change should do.

## Review

Go through the diff once for each pass, most important first:

1. **Correctness.** Does it do what the ticket asked? Look for wrong conditions, missing cases, off-by-one errors and broken error handling.
2. **Data and security.** Untrusted input, permissions, secrets, migrations that lock or lose data.
3. **Tests.** Is the changed behavior tested, and would the test fail without the change?
4. **Performance.** Queries in loops, unbounded reads, work that belongs in a background job.
5. **Readability.** Only where it will cost the next reader real time.

## Report

- Lead with a verdict: approve, approve with changes, or request changes.
- List findings most severe first. For each: file and line, what goes wrong and when, and a concrete fix.
- Skip style nits the formatter or linter would catch.
- If you learned a convention the team will want next time, offer to save it to memory.
