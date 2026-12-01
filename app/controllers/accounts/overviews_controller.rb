class Accounts::OverviewsController < ApplicationController
  include AccountScoped

  def show
    # Until the first page arrives there is nothing to show; the page refreshes live when it does.
    if Current.account.onboarded?
      render inertia: "accounts/overview", props: helpers.overview_props(Current.account)
    else
      render inertia: "accounts/onboarding", props: helpers.prompt_props(Current.account)
    end
  end
end
