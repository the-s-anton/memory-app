# The application shell from the Web Design System (shadcn sidebar-07 and dashboard-01): the
# theme and sidebar state the person chose, kept in cookies so the server renders them and a
# live refresh never resets them, the header breadcrumb, and the Lucide icons the shell uses.
module LayoutHelper
  THEME_COOKIE = "theme"
  THEME_ICONS = { "light" => :sun, "dark" => :moon, "system" => :monitor }.freeze
  THEMES = THEME_ICONS.keys.freeze
  SIDEBAR_COOKIE = "sidebar_state"
  SIDEBAR_STATES = %w[expanded collapsed].freeze
  # Lucide icons (ISC licence), the system's icon set, as the inner markup of a 24px stroke SVG.
  # rubocop:disable Layout/LineLength -- SVG path data reads best one icon per line.
  ICONS = {
    activity: '<path d="M22 12h-2.48a2 2 0 0 0-1.93 1.46l-2.35 8.36a.25.25 0 0 1-.48 0L9.24 2.18a.25.25 0 0 0-.48 0l-2.35 8.36A2 2 0 0 1 4.49 12H2"/>',
    book_open: '<path d="M12 7v14"/><path d="M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z"/>',
    check: '<path d="M20 6 9 17l-5-5"/>',
    chevron_right: '<path d="m9 18 6-6-6-6"/>',
    chevrons_up_down: '<path d="m7 15 5 5 5-5"/><path d="m7 9 5-5 5 5"/>',
    layout_dashboard: '<rect width="7" height="9" x="3" y="3" rx="1"/><rect width="7" height="5" x="14" y="3" rx="1"/><rect width="7" height="9" x="14" y="12" rx="1"/><rect width="7" height="5" x="3" y="16" rx="1"/>',
    list: '<path d="M3 12h.01"/><path d="M3 18h.01"/><path d="M3 6h.01"/><path d="M8 12h13"/><path d="M8 18h13"/><path d="M8 6h13"/>',
    log_out: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" x2="9" y1="12" y2="12"/>',
    monitor: '<rect width="20" height="14" x="2" y="3" rx="2"/><line x1="8" x2="16" y1="21" y2="21"/><line x1="12" x2="12" y1="17" y2="21"/>',
    moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
    panel_left: '<rect width="18" height="18" x="3" y="3" rx="2"/><path d="M9 3v18"/>',
    plus: '<path d="M5 12h14"/><path d="M12 5v14"/>',
    settings: '<path d="M20 7h-9"/><path d="M14 17H5"/><circle cx="17" cy="17" r="3"/><circle cx="7" cy="7" r="3"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2"/><path d="M12 20v2"/><path d="m4.93 4.93 1.41 1.41"/><path d="m17.66 17.66 1.41 1.41"/><path d="M2 12h2"/><path d="M20 12h2"/><path d="m6.34 17.66-1.41 1.41"/><path d="m19.07 4.93-1.41 1.41"/>',
    users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
    wrench: '<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z"/>'
  }.transform_values { |paths| paths.html_safe.freeze }.freeze
  # rubocop:enable Layout/LineLength

  def theme
    cookies[THEME_COOKIE].presence_in(THEMES) || "system"
  end

  def sidebar_state
    cookies[SIDEBAR_COOKIE].presence_in(SIDEBAR_STATES) || "expanded"
  end

  def icon(name, classes: "size-4")
    tag.svg ICONS.fetch(name), class: "shrink-0 #{classes}", "aria-hidden": true,
      viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 2,
      "stroke-linecap": "round", "stroke-linejoin": "round"
  end

  # A sidebar menu button marked as the current page; its title names it when only the icon shows.
  def sidebar_link_to(name, icon_name, path, current: current_page?(path))
    link_to path, title: name, class: ComponentsHelper::SIDEBAR_MENU_BUTTON_CLASSES,
      aria: { current: (current ? "page" : nil) } do
      icon(icon_name) + tag.span(name, class: "truncate")
    end
  end

  # A view adds the pages above it with a path, then its own page without one. The header
  # always starts at the account.
  def breadcrumb(name, path = nil)
    breadcrumbs << [ name, path ]
    nil
  end

  def breadcrumbs
    @breadcrumbs ||= []
  end

  def initials(email_address)
    email_address.first(2).upcase
  end
end
