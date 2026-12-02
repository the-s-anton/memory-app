# A section of an account's settings: each renders its own page with the shared section navigation.
module SettingsPage
  extend ActiveSupport::Concern

  included do
    include AccountScoped
  end

  private
  def render_settings(section, props = {})
    render inertia: "accounts/settings/#{section}",
      props: { sections: helpers.settings_sections(Current.account), **props }
  end
end
