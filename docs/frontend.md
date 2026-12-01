# TypeScript frontend

The default is Rails-rendered ERB, Turbo, Stimulus in strict TypeScript, Vite 8 and
Tailwind 4 through its Vite plugin. PostgreSQL and Rails own application state,
sessions, authorization, routing and business rules. Npm packages can provide rich
widgets without introducing a separate app, API, client router or Node runtime.
Node is required for development/CI and the image build; production runs Ruby and
compiled assets. Ruby and Node versions are pinned in mise and version files.

## Layout and commands

- app/javascript/entrypoints/application.ts loads Turbo, Active Storage and controllers.
- app/javascript/entrypoints/application.css imports the shared theme. The layout loads
  it with vite_stylesheet_tag before JavaScript, preventing unstyled first paint
  when development scripts load. Do not import the stylesheet through TypeScript.
- app/javascript/controllers contains typed Stimulus controllers; index.ts registers them.
- app/javascript/styles/application.css imports Tailwind with explicit source detection for
  TypeScript and Rails views/helpers. Documentation, tests and generated
  assets are not class sources.
- tsconfig.json enables strict type checking. Vite transpilation is not type checking.
- vite.config.ts owns build plugins; config/vite.json owns Rails integration settings.
  Its watchAdditionalPaths includes ERB/helpers so Tailwind classes invalidate cached builds.
- Propshaft remains for ordinary Rails assets; there is no import-map or second CSS build.

Run `bin/dev` for Rails, Vite and the persistent Solid Queue worker. Vite provides
module updates; Rails reloads application code normally. Run `npm run typecheck`,
`npm run lint` and `bin/rails test:system` for frontend verification. `bin/format`
formats Ruby plus frontend code through Biome. `bin/ci` includes these gates, npm
and gem audits, and a production assets build. No generated bundles belong in Git.

## Controllers and packages

Use `bin/rails generate stimulus feature_name` for initial structure, then rename
the generated .js file to .ts and refine it. Discovery loads only *_controller.ts;
remove the old JavaScript file. Nested paths use Stimulus's `--` namespace, and
underscores map to hyphens. Keep application behavior out of the registration code.

Use `declare readonly contentTarget: HTMLElement` for Stimulus-generated targets;
regular initialized class fields would shadow the framework accessors. Prefer
precise DOM types and unknown plus validation at external JSON boundaries. Avoid
unchecked any/casts and duplicated server business rules. Add browser regression
coverage for interaction/integration; add focused JS-unit tooling when actual pure
logic needs it rather than installing an unused testing framework.

Install packages with `npm install package` or `npm install --save-dev package`;
commit package.json and package-lock.json together. Use `npm ci` in setup/build/CI.
Evaluate bundle cost, accessibility, maintenance and Turbo connect/disconnect
behavior before adopting a plugin. Add teardown for widgets that retain listeners
or state. Do not expose secrets using VITE_ variables; those are browser-visible.

Use semantic HTML, labels, visible focus, validation recovery and reduced-motion
behavior. Verify keyboard operation and actual desktop/mobile widths. The header's
account switcher (`disclosure_controller.ts`) is the working TypeScript/Stimulus example,
covered by `test/system/accounts_test.rb`.

## Progressive collection loading

Use bounded queries with stable ordering. Prefer a lazy Turbo continuation frame
with a Rails-generated next URL and a real next-page link as the no-JavaScript
fallback. Keep previous content in place. Use numbered pagination when readers
need stable positions. Do not add a parallel client-side pagination state store.
Verify unique frame IDs, empty/end states, publication filtering, keyboard links,
full-page navigation and mobile overflow. A pagination gem or shared component
should be introduced when a real collection requires it, not assumed to exist.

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

Keep one central theme for spacing, typography, surfaces, text, controls and status
colors. The app uses the Web Design System (shadcn/ui new-york-v4, Neutral theme, Geist
fonts self-hosted through @fontsource-variable) ported to Tailwind and ERB, without React:
its semantic tokens (`background`, `foreground`, `card`, `muted`, `primary`, `border`, `ring`,
`sidebar-*`, `chart-*`, each surface with a `-foreground` partner) live as CSS variables in
app/javascript/styles/application.css, with dark values under prefers-color-scheme, and its
components (button, input, card, badge, tabs, sidebar link, alert, empty state) are complete class
strings in ComponentsHelper. Views use only these roles, never raw palette colors, except the
green "added" diff line and the yellow search highlight, which the system has no role for. The theme lives in that file; extend
its actual tokens rather than copying product-specific palettes. Prefer Tailwind's
standard scale. Avoid arbitrary utilities, inline CSS and dynamic class fragments.
Use complete class strings so the build can discover them.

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
scrollable at narrow widths. Clean up transient overlays before Turbo caching.
Audit light/dark themes, mobile/tablet/desktop, hard refresh and navigation. Avoid
hiding unstyled-content flashes with artificial loading delays; load styles in
the document head. Inspect browser output rather than relying on asset builds.

## Content and product decisions

If the application renders Markdown or external content, sanitize it at the render
boundary and test unsafe links/HTML. Keep content schemas and publishing rules in
the owning feature's documentation. Record accepted screen compositions separately
from these portable engineering practices; do not carry another application's
marketing layout, taxonomy or typography into every new product.
