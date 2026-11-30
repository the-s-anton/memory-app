# Interface and public-content patterns

These are reusable design rules, not a claim that this starter already contains a
component library, chart renderer, account settings or CMS. Implement the smallest
shared primitive when a real product needs it. Follow [frontend](frontend.md).

## Composition and navigation

Use one page heading and a clear next action. Nested destinations use breadcrumbs
to their collection; top-level destinations do not need a redundant trail. Use
ordinary route links with `aria-current` for page navigation, reserving ARIA tabs
for actual in-page tab panels. Keep active navigation visible at narrow widths.

A section owns its boundary; adjacent cells must not each draw the same border.
Group introductions with their content. Keep application control density distinct
from marketing typography. Framed marketing directories use adjoining square cells
and shared edges, not a different floating card style on every page. Prose uses a
comfortable reading width; tables can scroll inside their region without widening
the document. Avoid fixed text heights and decorative aspect ratios on text cards.

Settings should separate personal preferences, workspace configuration and developer
access by ownership. Group content into labelled sections and consistent rows with
controls beside their labels. Routine editable preferences can save quietly with
visible pending/error feedback; destructive or consequential actions remain explicit.
Use real buttons for actions and links for navigation. Hide technical configuration
behind a clearly named developer destination without making primary setup depend on it.

## Forms and overlays

Native inputs own values, validation, autofill, password-manager support and submit
semantics. Return and the submit button must follow the same path. Enhanced controls
preserve disabled, readonly, required, error and existing-value states. Do not block
IME composition or ordinary text editing shortcuts. Offer a precise numeric input
when a slider alone cannot express the user's intended value.

A fixed list can use a styled native select; build a combobox only when its search
or interaction provides value. Canonical values and the user's search text are
different. Abort superseded remote searches and reject stale responses. Loading,
empty and error messages are not selectable choices. No redundant option-count footer.

Dropdown arrows reflect expanded state. Provide arrows, Home/End, Escape and normal
Tab behavior appropriate to the control. Focus, hover and selected state must remain
distinct. Keep focus outlines visible without adding a second thick border or moving
layout. Tooltips supplement a named control and remain reachable on hover/focus;
Escape dismisses them. Essential actions do not belong in a tooltip.

Date ranges stay staged until Apply. Presets and custom choices have an explicit
selected state; Cancel/Escape restore the committed range. Keep custom selection in
the overlay rather than expanding the toolbar. Use consistent rounded-square day
cells, bounded calendar scrolling and date-only arithmetic. Validate limits on the
server as well as in the calendar. Provide a usable native fallback.

Dialogs restore focus, contain keyboard navigation and scroll safely. Close/disconnect
must stop observers, positioning work and asynchronous callbacks. Crossing responsive
breakpoints must not strand focus or leave invisible interactive overlays. Use a
single positioning owner if native layout is insufficient. Runtime coordinates are
measurements, not permission for one-off typography or color values.

File inputs retain native ownership. Browsing and dropping use the same validation
path; errors preserve retry where possible. Server-side content/size validation is
mandatory even when client feedback is immediate. Revoke temporary object URLs.

References: [combobox](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/),
[date dialog](https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/examples/datepicker-dialog/),
[hover/focus content](https://www.w3.org/WAI/WCAG22/Understanding/content-on-hover-or-focus.html),
[Stimulus resilience](https://stimulus.hotwired.dev/handbook/designing-for-resilience).

## Charts, loading and themes

Reserve geometry in server HTML before JavaScript or lazy content arrives. Skeletons
match the final structure, use a restrained shared animation and respect reduced
motion. Failed loading restores a useful fallback and retry action; it must not
leave a permanent shimmer. Background refresh preserves existing useful content.

Charts need title, units, period/time zone and a useful interpretation. Distinguish
missing values from measured zero. Preserve gaps, reject nonfinite values and bound
series/point counts. Use zero baselines where comparison requires them; don't invent
infinite percentage change from a zero denominator or imply that every decline is bad.
Never accept executable callbacks or arbitrary library configuration from content JSON.

One tooltip owner prevents duplicates. Pointer events must not oscillate between the
plot and its own tooltip. Plot padding must accommodate full markers at minimum and
maximum values. Offer touch and keyboard inspection plus accessible table data; no
JavaScript or chart failure must still expose the values. Clean up instances and
listeners before Turbo caches/restores navigation.

Use semantic series colors plus labels/patterns, and reserve status colors for actual
states. Respect System/Light/Dark when those preferences exist; render the initial
choice before paint to avoid flashing. Test hard refresh, navigation, hover, keyboard,
empty/loading/error states and mobile/tablet/desktop in both themes. Automated
screenshots do not establish screen-reader conformance.

References: [complex images](https://www.w3.org/WAI/tutorials/images/complex/),
[chart accessibility](https://www.chartjs.org/docs/latest/general/accessibility.html).

## Content and agent discovery

Keep published content, canonical URLs, publication dates and metadata owned by one
record/source. Drafts and scheduled content must be excluded consistently from all
public formats, related lists, indexes and sitemaps. Paginate complete directories;
do not silently cap discoverability or dump all article bodies into a listing.
Imports should be idempotent and preserve operator edits under an explicit policy.
Use stable slugs/anchors and preserve redirects when destinations change.

HTML remains semantic and useful without JavaScript. A Markdown alternate should
represent the same content, not a separate bot-only pitch. Use content negotiation,
`Vary: Accept`, canonical/alternate links and Rails-generated absolute URLs. Sanitize
Markdown/HTML and embedded JSON; do not evaluate author content as ERB or expose file
paths. A concise discovery index can point to paginated resources. It is not a
promise of search ranking, indexing or AI citations.

Do not fabricate testimonials, authors, results, dates or numerical product claims.
Distinguish demonstrations from live data. Publish original, useful content answering
real questions. Preserve legal wording during technical refactors; draft legal
research is not an approved policy. Track asset provenance and licensing, reserve
image dimensions, use responsive formats and avoid shipping expensive browser image
transformations that can be prepared once during asset production.

Maintain an inspectable component specimen and coverage map when a design system
exists. Record what was checked, the revision and viewport; design-file parity and
live-provider behavior need their own evidence. Do not copy old screenshot findings
or branded token catalogs into a new product as if they were current verification.
