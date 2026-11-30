# Reusable guideline coverage

This map records how the source application's engineering guidance is represented
in the starter. Product behavior, brand identity and historical test results are
not portable requirements. The starter remains generic and runnable without a
business schema. Code and current checks outrank historical documents.

| Source guideline group | Starter destination and treatment |
| --- | --- |
| Working contract, architecture | `AGENTS.md`, `architecture.md`: generators, ownership, execution loop, publication boundaries; architecture reflects actual starter files |
| Code style | `code-style.md`: declaration order, namespaces, trait concerns, normalization, enums, schema constraints, model lifecycle, routes, optional public identifiers |
| Performance | `performance.md`: bounded queries, eager loading, counter caches, cache ownership and Bullet; AI capacity in `ai-applications.md` |
| Frontend | `frontend.md`: strict TypeScript, Vite/Hotwire lifecycle, progressive enhancement, shared tokens; no fictional installed component library |
| Application interface, charts, interaction/navigation guides | `interface-patterns.md`: section borders, forms, keyboard behavior, staged filters, settings, tooltips, skeletons, chart semantics and themes |
| Design-system reference, coverage, handoff, visual review, responsive review | `interface-patterns.md`, `browser-qa.md`: reusable verification/composition rules; branded specimen geometry and completed reviews are excluded |
| Design-system JSON inventories, mappings, contrast/form audits | Do not copy stale application artifacts. The interface guide requires a current specimen and coverage evidence when a product implements its system |
| Marketing components, content, layout, visuals and website | `interface-patterns.md`: publication, sanitization, pagination, canonical/Markdown discovery, factual claims, asset provenance and section composition; product site map and sales workflow excluded |
| Content templates | Content standards in `interface-patterns.md`; no domain-specific article taxonomy, pricing or example claims copied |
| Legal drafts, reference review and font/icon licenses | Preserve source-specific licenses with actual reused assets; no assets copied here. Legal text and business agreements are excluded; approval and source-integrity rules remain in interface guidance |
| Development, deployment | Starter-specific `development.md`, `deployment.md` retained: runtime, secrets, setup and independent worker/provider acceptance; source-specific accounts, domains and SDK release setup excluded |
| Testing, verification | `testing.md`, `verification.md`, CI and browser gates retained; old source test counts are not attributed to this starter |
| Agent workflows, evaluations, six skills and skill mirrors | `agent-workflow.md`, `agent-evaluation.md`, `.agents/skills/` and `.claude/skills/`: bounded context, owner-first work, regression evidence and handoffs |
| Framework upgrades | `framework-upgrades.md`: stable release verification and toolchain compatibility |
| Product integration/dashboard guides | Generic authorization, remote configuration, agent discovery, audit and setup lessons in `code-style.md`, `interface-patterns.md`, `mcp.md`; domain SDK and commercial contracts excluded |
| Plans and handoffs | Index/format and reusable starter plans retained; product history, identities, metrics and private execution details excluded |
| Enforcement scripts | Existing `bin/architecture`, `bin/check-docs`, formatter, type checks, security audits and CI remain executable gates. Product route/schema checks are not transplanted |
| AI/MCP research additions | `ai-applications.md`, `mcp.md`: dated primary sources, persisted integration, privacy, model management, bounded execution and evaluation |

## Portability check

Before publishing a starter change, scan instructions, examples and configuration
for private paths, identities, credentials, branded domains and references to files
that exist only in the source application. Keep practical framework and research
links. Keep neutral placeholders only where the setup requires a concrete example.
Do not replace source-specific assertions with generic-looking claims that have not
been tested in this repository.
