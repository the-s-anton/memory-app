# The signed-in app shell (app/javascript/layouts/app_layout.tsx, the design system's sidebar-07
# block): the theme and sidebar state the person chose, kept in cookies so the server renders
# them the same way on every page, and the shell's data shared with every Inertia page.
module LayoutHelper
  THEME_COOKIE = "theme"
  THEMES = %w[light dark system].freeze
  # The design system's sidebar writes this cookie as "true" or "false" when it is toggled.
  SIDEBAR_COOKIE = "sidebar_state"

  def theme
    cookies[THEME_COOKIE].presence_in(THEMES) || "system"
  end

  def sidebar_open?
    cookies[SIDEBAR_COOKIE] != "false"
  end

  def shell_props
    {
      product_name: Rails.configuration.x.product_name,
      user: {
        email_address: Current.user.email_address,
        initials: Current.user.email_address.first(2).upcase
      },
      theme: theme,
      sidebar_open: sidebar_open?,
      sign_out_path: session_path,
      new_account_path: new_account_path,
      accounts: Current.user.memberships.alphabetically.map do |membership|
        account_choice_props(membership)
      end,
      account: (account_shell_props(Current.account) if Current.account)
    }
  end

  private
  def account_choice_props(membership)
    {
      id: membership.account_id,
      name: membership.account.name,
      description: account_description(membership.account),
      role: membership.owner? ? "Owner" : "Member",
      path: account_root_path(membership.account),
      current: membership == Current.membership
    }
  end

  def account_shell_props(account)
    {
      id: account.id,
      name: account.name,
      description: account_description(account),
      personal: account.personal?,
      paths: {
        overview: account_root_path(account),
        memories: account_memories_path(account),
        new_memory: new_account_memory_path(account),
        activity: account_changes_path(account),
        maintenance: account_maintenance_path(account),
        index: account_memory_index_path(account),
        members: (account_invitations_path(account) unless account.personal?),
        settings: account_settings_path(account),
        connect: account_settings_path(account, anchor: "connect-assistant")
      },
      live_stream: Turbo::StreamsChannel.signed_stream_name([ account, :memory ])
    }
  end

  def account_description(account)
    account.personal? ? "Personal memory" : "Shared memory"
  end
end
