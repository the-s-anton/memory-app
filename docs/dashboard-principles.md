# Dashboard principles

Assistants are the real users of memory: they read and write it over MCP. People use the
web app to glance at what their assistants know and did. So the dashboard must be impossible
to misread by someone who has never heard of MCP, embeddings or slugs.

These rules come from how Stripe runs a dashboard for non-technical people on top of a very
technical product (Katie Dill, Stripe's head of design, on YC's Design Review and in
[How Stripe crafts quality products](https://creatoreconomy.so/p/how-stripe-crafts-quality-products-katie-dill);
Stripe's own [Dashboard basics](https://docs.stripe.com/dashboard/basics) and
[Stripe Apps design patterns](https://docs.stripe.com/stripe-apps/patterns)).

1. **Useful, then usable, then beautiful.** Each page answers one question first. Craft is
   required, but it never replaces the answer.
2. **One purpose per page.** Home: this week at a glance (four key numbers with a daily trend,
   recent changes, recently updated pages), each linking once to its full page. Memories: every page. A memory page:
   what it says. Activity: every save and why. Analytics: growth, use and accuracy.
   Settings: the account, people, assistants and data. Nothing appears on two pages.
3. **Plain words that match what happens.** "Saved" and "Turned away", not "applied" and
   "rejected"; "What assistants see", not "Index"; no rule names, slugs or protocol names in
   labels. A label says where it leads.
4. **Show little, let people dig.** The page states the answer; detail opens on demand (the
   History dialog, filters, Analytics behind a single button). Technical views (the assistant's
   page list) sit one level down, never in the main navigation.
5. **No empty boxes.** A section with nothing to show disappears, unless the whole page is
   empty, which gets one explicit empty state that says what will fill it.
6. **One link per destination per screen.** Navigation lives in the sidebar, page actions in
   the header row, and a card links to its full list once.
7. **The same patterns everywhere.** Lists, filters, badges, empty and loading states use the
   design system's components and tokens; no one-off spacing or colours.
8. **Colour carries meaning, never decoration.** Neutral surfaces; the blue primary marks what
   you can act on or where you are (links, primary buttons, focus rings, the current sidebar
   item, chart lines). Status colours only for status: amber for a turned-away save, red for
   destructive actions and errors, green for success. No tinted cards, per-kind colours or
   decorative gradients.
9. **Explain on demand.** A number, chart or measure shows its label and value; the sentence
   that explains it sits behind a small info icon beside the label (`InfoTip`: hover with a
   mouse, tap or keyboard elsewhere). Keep inline text for data, such as "+5 this week".
10. **One page width.** Dashboards and lists (Home, Memories, Activity, Analytics, Skills) use
   the full content width; reading (a memory or skill page) and forms (Settings, a new account)
   use a narrower measure. Rows stay one line where possible and truncate with the full text a
   click away.
   From tablets up the content panel is a fixed frame and only its content scrolls; phones
   scroll the page.
11. **Quiet elevation.** Resting surfaces (cards, the content panel, buttons) are separated by
   borders with at most a faint edge shadow in light and none in dark; only what floats
   (menus, popovers, dialogs) gets a soft lift. Shadows come from the theme's `--shadow-*`
   tokens, never per component.
12. **Products erode as they grow.** After every change, walk the main journeys (open Home,
   find a page, read it, check its history, check what was turned away) on phone, tablet and
   desktop, light and dark.
