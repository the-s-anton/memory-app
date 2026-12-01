# The Web Design System's components (shadcn/ui new-york-v4) as complete Tailwind class
# strings, so ERB views share one look and the Tailwind build can find every class.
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
  GHOST_BUTTON_CLASSES = "#{BUTTON_BASE_CLASSES} hover:bg-accent hover:text-accent-foreground " \
    "dark:hover:bg-accent/50"
  ICON_BUTTON_CLASSES = GHOST_BUTTON_CLASSES.sub("h-9", "size-9").sub(" px-4 py-2", "")
  DESTRUCTIVE_BUTTON_CLASSES = "#{BUTTON_BASE_CLASSES} bg-destructive text-white shadow-xs " \
    "hover:bg-destructive/90 dark:bg-destructive/60"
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
  BADGE_BASE_CLASSES = "inline-flex w-fit shrink-0 items-center justify-center gap-1 " \
    "whitespace-nowrap rounded-md border px-2 py-0.5 text-xs font-medium"
  BADGE_CLASSES = {
    secondary: "#{BADGE_BASE_CLASSES} border-transparent bg-secondary text-secondary-foreground",
    outline: "#{BADGE_BASE_CLASSES} text-foreground",
    destructive: "#{BADGE_BASE_CLASSES} border-transparent bg-destructive/10 text-destructive",
    default: "#{BADGE_BASE_CLASSES} border-transparent bg-primary text-primary-foreground"
  }.freeze
  ALERT_CLASSES = "w-full rounded-lg border bg-card px-4 py-3 text-sm text-card-foreground"
  EMPTY_CLASSES = "flex flex-col items-center justify-center gap-2 rounded-lg border " \
    "border-dashed p-6 text-center text-sm text-muted-foreground md:p-12"
  PAGE_TITLE_CLASSES = "text-2xl font-semibold tracking-tight md:text-3xl"
  PAGE_DESCRIPTION_CLASSES = "mt-1 text-muted-foreground"
  SECTION_TITLE_CLASSES = "text-lg font-semibold tracking-tight"
  TAB_LIST_CLASSES = "inline-flex h-9 w-fit max-w-full items-center overflow-x-auto rounded-lg " \
    "bg-muted p-1 text-muted-foreground"
  TAB_CLASSES = "inline-flex h-full items-center justify-center whitespace-nowrap rounded-md " \
    "px-3 text-sm font-medium transition-colors hover:text-foreground " \
    "aria-[current=page]:bg-background aria-[current=page]:text-foreground " \
    "aria-[current=page]:shadow-sm dark:aria-[current=page]:bg-input/30 #{FOCUS_RING_CLASSES}"
  SIDEBAR_LINK_CLASSES = "flex h-8 w-full items-center gap-2 rounded-md px-2 text-sm " \
    "text-sidebar-foreground hover:bg-sidebar-accent hover:text-sidebar-accent-foreground " \
    "aria-[current=page]:bg-sidebar-accent aria-[current=page]:font-medium " \
    "aria-[current=page]:text-sidebar-accent-foreground #{FOCUS_RING_CLASSES}"

  def badge(text, variant: :secondary, **options)
    tag.span text, class: BADGE_CLASSES.fetch(variant), **options
  end

  # A sidebar or tab link marked as the current page when its path is the one requested.
  def nav_link_to(name, path, classes:, current: current_page?(path))
    link_to name, path, class: classes, aria: { current: (current ? "page" : nil) }
  end
end
