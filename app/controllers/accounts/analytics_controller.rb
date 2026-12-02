class Accounts::AnalyticsController < ApplicationController
  include AccountScoped

  def show
    analytics = Account::Analytics.new(Current.account, days: params[:days].to_i)
    render inertia: "accounts/analytics", props: helpers.analytics_props(analytics)
  end
end
