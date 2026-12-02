# TypeScript frontend

The signed-in app is React 19 pages served by Rails through Inertia (inertia_rails and
@inertiajs/react), built with Vite 8, strict TypeScript and Tailwind 4. Rails still owns
state, sessions, authorization, routing and business rules: controllers `render inertia:`
with props built by helpers, and there is no API, client router or Node runtime. The few
public pages (home, sign-in, invitations, OAuth consent, privacy) stay ERB with Stimulus.
Node is required for development/CI and the image build; production runs Ruby and compiled
assets. Ruby and Node versions are pinned in mise and version files.

What goes on each signed-in page, and how it is worded, follows
[Dashboard principles](dashboard-principles.md).

## Layout and commands

- app/javascript/entrypoints/inertia.tsx boots the React app; pages live in
  app/javascript/pages/<controller>/<page>.tsx and the name in `render inertia:` picks one.
- app/views/layouts/inertia.html.erb is the React layout (theme on `<html data-theme>`,
  stylesheet in the head). app/views/layouts/application.html.erb serves the ERB pages, and
  entrypoints/application.ts loads only Active Storage and the Stimulus controllers.
- app/javascript/layouts/app-layout.tsx is the signed-in shell; app/javascript/components/app
  holds the app's own components; app/javascript/components/ui holds the design system.
- Shared props: `inertia_share` sends `shell` (LayoutHelper#shell_props: user, accounts,
  the current account's route-helper paths and its live stream). Page props come from
  helpers (`*_props` in AccountsHelper and MemoriesHelper) and are typed in
  app/javascript/types/index.ts. Every path comes from a Rails route helper.
- Forms use Inertia's `<Form>` posting the same Rails params as before. A failed write
  redirects back with `inertia: { errors: ... }` (full messages); the page keeps what the
  person typed because Inertia preserves the component on error. Flash notices show as
  sonner toasts.
- Live updates: `useLiveRefresh` (lib/live.ts) subscribes with Action Cable to the account's
  Turbo stream (`Account#refresh_open_pages` still broadcasts) and calls `router.reload()`.
- Theme and sidebar state live in cookies (`theme`, `sidebar_state`) so the server renders
  them on the first paint.
- tsconfig.json enables strict type checking; `@/` maps to app/javascript. Vite
  transpilation is not type checking.
- vite.config.ts owns build plugins (React, Tailwind); config/vite.json owns Rails integration.

Run `bin/dev` for Rails, Vite and the Solid Queue worker. Run `npm run typecheck`,
`npm run lint` and `bin/rails test:system` for frontend verification. `bin/format`
formats Ruby plus frontend code through Biome. `bin/ci` includes these gates, npm
and gem audits, and a production assets build. No generated bundles belong in Git.

## Tests

Controller and integration tests assert the page and its props with
`inertia_rails/minitest` (`assert_inertia_component "memories/show"`, `inertia.props[:memory]`),
not HTML. Rendering, menus, dialogs and form round trips are covered by system tests in a
real browser (`test/system`), which name icon buttons by their aria-label.

## Packages

Install packages with `npm install package` or `npm install --save-dev package`;
commit package.json and package-lock.json together. Use `npm ci` in setup/build/CI.
Evaluate bundle cost, accessibility and maintenance before adopting a package. Do not
expose secrets using VITE_ variables; those are browser-visible. Stimulus controllers for
the ERB pages are generated with `bin/rails generate stimulus` and converted to TypeScript.

## Collections

Use bounded queries with stable ordering and pagy, with the counter caches as the count.
Controllers send `pagination_props(pagy)` (page, last, previous and next paths) and pages
render `PaginationNav`. Do not add a parallel client-side pagination state store.

## Build and deployment

`bin/setup --skip-server` installs both dependency sets, prepares the database and
builds initial development assets. `bin/rails assets:precompile` builds Vite assets
for production. Docker installs locked npm dependencies in its build stage, then
removes node_modules; the final runtime does not contain Node or a Vite server.
Production source maps are disabled. Do not add parallel import-map/esbuild builds.

References: [Vite Rails](https://vite-ruby.netlify.app/guide/rails.html),
[Vite production builds](https://vite-ruby.netlify.app/guide/deployment),
[Tailwind Vite integration](https://tailwindcss.com/docs/installation/using-vite).

## Design system and Tailwind

The app uses the Web Design System: shadcn/ui new-york-v4, Neutral theme, Geist fonts
self-hosted through @fontsource-variable. Its components are vendored with the shadcn CLI
(`npx shadcn@latest add <component>`, configured by components.json) into
app/javascript/components/ui and used as they are; add the design system's component
rather than hand-building one. Vendored files are excluded from Biome and keep upstream's
own arbitrary-value classes; app code (components/app, pages, layouts) follows the
no-arbitrary-values rule. The shell follows the system's blocks: sidebar-07 navigation in
dashboard-01's inset layout, with a site header (sidebar trigger, breadcrumb, theme menu).
Pages are mobile first and single column: lists are Tables and Item groups inside Cards,
filters are Tabs or a Select, empty states use Empty, confirmations use AlertDialog.

Semantic tokens (`background`, `foreground`, `card`, `muted`, `primary`, `border`, `ring`,
`sidebar-*`, `chart-*`) live as CSS variables in app/javascript/styles/application.css, with
dark values selected by `data-theme` (light, dark or system). Pages use only these roles,
never raw palette colors, except the green "added" diff line, which the system has no role
for. The ERB pages use the matching class strings in ComponentsHelper.

Extract reusable components when repeated behavior needs one owner. Rails partials
are sufficient; add a component library only for a demonstrated benefit. Do not
refer to components that the application has not implemented. Keep branded assets,
fonts and product-specific design decisions out of generic engineering policy.

Use semantic headings, labelled native inputs, associated errors and visible
keyboard focus. Provide hover, pressed, selected, disabled, loading and validation
states. Color supplements text/icon status; never communicates status alone.
Use semantic border roles for subtle separators versus interactive controls and
avoid adjacent elements each drawing the same separator. Keep touch targets usable
when tightening icon size. Actions use buttons; navigation uses links.

Build a shared settings row with label/help and its control, stacking on narrow
screens. Group fields by purpose and ownership; use concise section names. Keep
personal and workspace state distinct. Preserve entered values after validation.
Dropdowns need visible selected states, Escape and keyboard navigation, focus
return and a trigger whose expanded state matches its chevron. A range picker
keeps draft values until Apply; Cancel discards them.

Reserve stable space for asynchronous numbers, charts, images and lazy content.
Skeletons match the final layout and respect reduced motion. Preserve useful data
during refresh instead of clearing entire screens. Chart hover overlays must not
capture pointer events or cause tooltip duplication and layout changes. Keep
markers unclipped at boundaries and show missing measurements honestly.

Dialogs must trap focus, support Escape, restore the trigger and keep content
scrollable at narrow widths.
Audit light/dark themes, mobile/tablet/desktop, hard refresh and navigation. Avoid
hiding unstyled-content flashes with artificial loading delays; load styles in
the document head. Inspect browser output rather than relying on asset builds.

## Content and product decisions

If the application renders Markdown or external content, sanitize it at the render
boundary and test unsafe links/HTML. Keep content schemas and publishing rules in
the owning feature's documentation. Record accepted screen compositions separately
from these portable engineering practices; do not carry another application's
marketing layout, taxonomy or typography into every new product.
