class Accounts::SettingsController < ApplicationController
  include AccountScoped

  def show
    render inertia: "accounts/settings", props: helpers.setup_props(Current.account).merge(
      download_path: account_download_path(Current.account)
    )
  end
end
