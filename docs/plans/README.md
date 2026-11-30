# Plans and decisions

This is the canonical index for durable technical plans. A chat discussion is not
a saved plan. Before saying a plan is saved, create its file and add a link here.
The product's version plans (`memory-vN-tech-plan.md` and `memory-vN-build-tasks.md`)
are tracked in the [roadmap](ROADMAP.md), which says which version is current.

| Maintenance plan | Status |
| --- | --- |
| [Agent-first Rails starter](2026-11-13-agentic-starter.md) | Implementing; portable guidelines, AI persistence and MCP practices |
| [Agent workflows and verification](2026-10-23-agent-workflows.md) | Complete; direct main publication authorized |
| [Typed monolith setup](2026-10-23-typescript-monolith.md) | Complete; local acceptance verified |

Use `YYYY-MM-DD-short-topic.md` for work that spans sessions, changes a public
contract or needs an architectural decision. Small fixes need no plan document.

A plan contains:

- Status: proposed, accepted, implementing, complete or superseded; date and owner.
- User outcome and observable acceptance criteria; scope and exclusions.
- Current evidence, assumptions, affected owners/callers and boundaries.
- Chosen approach, meaningful alternatives and reason for the decision.
- Small implementation slices, tests and operational/migration/rollback needs.
- Open decisions and the exact next action.

Keep one authoritative plan per topic. Update the index and link superseding plans;
do not silently lose accepted decisions. Completion requires evidence, not checked
boxes alone. Keep transient execution details in a [handoff](../handoffs/README.md).
