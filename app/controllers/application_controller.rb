class ApplicationController < ActionController::Base
  include Authentication, Pagy::Method

  # Every signed-in Inertia page gets the shell: the person, their accounts and the account's
  # navigation (LayoutHelper#shell_props).
  inertia_share { { shell: helpers.shell_props } if authenticated? }

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting,
  # and CSS :has.
  allow_browser versions: :modern
end
