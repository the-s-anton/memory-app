## Change

Describe the user-visible problem and resulting behavior.

## Evidence

- Observed failing assertion/trace:
- Focused passing checks:
- CI and UI checks, when relevant:
- Remaining limitation:

## Review

- Names, model order, namespace and ownership follow docs/code-style.md.
- Concerns have one cohesive responsibility; no speculative layers.
- Queries are bounded; Prosopite N+1 findings and repeated counts are addressed.
- Counter-cache changes include a backfill and reconciliation plan when needed.
- Initial Rails components came from generators; gems were added with bundle add.
