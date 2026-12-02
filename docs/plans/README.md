# Plans and decisions

This is the canonical index for durable technical plans. A chat discussion is not
a saved plan. Before saying a plan is saved, create its file and add a link here.
The product's version plans (`memory-vN-tech-plan.md` and `memory-vN-build-tasks.md`)
are tracked in the [roadmap](ROADMAP.md), which says which version is current.

| Plan | Status |
| --- | --- |
| [Memory v1 tech plan](memory-v1-tech-plan.md) and [build tasks](memory-v1-build-tasks.md) | Current (see the roadmap) |
| [Memory v2 connectors](archive/memory-v2-tech-plan.md) | Shelved 2026-12-02; in `archive/` |

The starter template's own plans (2026-10-23 and 2026-11-13) were completed and
removed on 2026-12-02; git history keeps them.

Use `YYYY-MM-DD-short-topic.md` for work that spans sessions, changes a public
contract or needs an architectural decision. Small fixes need no plan document.

A plan contains:

- Status: proposed, accepted, implementing, complete or superseded; date and owner.
- User outcome and observable acceptance criteria; scope and exclusions.
- Current evidence, assumptions, affected owners/callers and boundaries.
- Chosen approach, meaningful alternatives and reason for the decision.
- Small implementation slices, tests and operational/migration/rollback needs.
- Open decisions and the exact next action.

Keep one authoritative plan per topic. Update the index, move finished or superseded plans to `archive/`;
do not silently lose accepted decisions. Completion requires evidence, not checked
boxes alone. Keep transient execution details in a [handoff](../handoffs/README.md).
