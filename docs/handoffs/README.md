# Handoffs and resumption

For unfinished work that must survive a session, use `YYYY-MM-DD-short-topic.md`
here, linking its durable plan where one exists. Do not create a handoff for every
small completed edit. Keep raw logs/screenshots in ignored `tmp/agent-evidence/`;
those paths may expire and are not portable evidence.

Include only:

- Objective, acceptance criteria, plan link and current status.
- Repository, branch and exact HEAD; identify any uncommitted files and their owner.
- Decisions and constraints that cannot be recovered cheaply from the diff.
- Actual failing assertion/trace and passing command/results, with the revision tested.
- Remaining work, blockers, known limitations and one concrete next action.
- External actions already authorized; never infer deployment or merge authority.

On resume, run `git status --short` and `git rev-parse HEAD`, inspect the relevant
diff, and verify the handoff still matches reality. Treat old notes as leads, not
current state. Do not repeat green checks unless revisions or uncertainty justify it.
Remove obsolete execution notes after incorporating durable decisions into their
owning docs. Never store secrets, real customer records or provider payloads here.
