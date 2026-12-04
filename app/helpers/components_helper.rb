# The design system's classes for the few server-rendered ERB pages (home, sign-in, invitations),
# so they match the React app's shadcn/ui components (app/javascript/components/ui).
module ComponentsHelper
  FOCUS_RING_CLASSES = %w[
    outline-none focus-visible:ring-3 focus-visible:ring-ring/50 focus-visible:border-ring
  ].join(" ")
  BUTTON_BASE_CLASSES = [
    *%w[
      inline-flex
      h-9
      shrink-0
      items-center
      justify-center
      gap-2
      whitespace-nowrap
      rounded-md
      px-4
      py-2
      text-sm
      font-medium
      transition-all
      disabled:pointer-events-none
      disabled:opacity-50
    ],
    FOCUS_RING_CLASSES
  ].join(" ")
  PRIMARY_BUTTON_CLASSES = "#{BUTTON_BASE_CLASSES} bg-primary text-primary-foreground shadow-xs " \
    "hover:bg-primary/90"
  SECONDARY_BUTTON_CLASSES = "#{BUTTON_BASE_CLASSES} border bg-background shadow-xs " \
    "hover:bg-accent hover:text-accent-foreground dark:border-input dark:bg-input/30 " \
    "dark:hover:bg-input/50"
  FIELD_CLASSES = [
    *%w[
      block
      h-9
      w-full
      min-w-0
      rounded-md
      border
      border-input
      bg-transparent
      px-3
      py-1
      text-base
      shadow-xs
      transition-colors
      placeholder:text-muted-foreground
      aria-invalid:border-destructive
      dark:bg-input/30
      md:text-sm
    ],
    FOCUS_RING_CLASSES
  ].join(" ")
  TEXTAREA_CLASSES = FIELD_CLASSES.sub("h-9", "min-h-16").sub("py-1", "py-2")
  CHECKBOX_CLASSES = "size-4 shrink-0 cursor-pointer rounded-sm accent-primary " \
    "#{FOCUS_RING_CLASSES}"
  LABEL_CLASSES = "mb-2 block text-sm leading-none font-medium"
  LINK_CLASSES = "font-medium underline underline-offset-4 hover:text-muted-foreground " \
    "#{FOCUS_RING_CLASSES} rounded-sm"
  QUIET_LINK_CLASSES = "text-sm text-muted-foreground hover:text-foreground " \
    "#{FOCUS_RING_CLASSES} rounded-sm"
  CARD_CLASSES = "flex min-w-0 flex-col gap-6 rounded-xl border bg-card py-6 " \
    "text-card-foreground shadow-sm"
  CARD_HEADER_CLASSES = "grid gap-1.5 px-6"
  CARD_TITLE_CLASSES = "leading-none font-semibold"
  CARD_DESCRIPTION_CLASSES = "text-sm text-muted-foreground"
  CARD_CONTENT_CLASSES = "px-6"

  # The public home page's paper-and-ink look (the --paper and --ink tokens).
  SITE_BUTTON_BASE_CLASSES = [
    *%w[
      inline-flex
      h-11
      items-center
      justify-center
      gap-2
      whitespace-nowrap
      rounded-sm
      px-5
      font-mono
      text-sm
      font-medium
      transition-colors
      outline-none
      focus-visible:ring-3
      focus-visible:ring-critter/50
    ]
  ].join(" ")
  SITE_PRIMARY_BUTTON_CLASSES = "#{SITE_BUTTON_BASE_CLASSES} bg-ink text-paper hover:bg-ink/85"
  SITE_SECONDARY_BUTTON_CLASSES = "#{SITE_BUTTON_BASE_CLASSES} border border-ink text-ink " \
    "bg-paper hover:bg-ink/5"
  SITE_LINK_CLASSES = "rounded-sm text-ink-muted underline-offset-4 hover:text-ink " \
    "hover:underline outline-none focus-visible:ring-3 focus-visible:ring-critter/50"
  SITE_INLINE_LINK_CLASSES = "rounded-sm font-medium text-ink underline decoration-ink/40 " \
    "underline-offset-4 hover:decoration-ink outline-none focus-visible:ring-3 " \
    "focus-visible:ring-critter/50"
  SITE_EYEBROW_CLASSES = "font-mono text-xs tracking-widest text-ink-muted uppercase"
end
