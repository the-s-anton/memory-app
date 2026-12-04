# A marketing page (home, privacy, terms): public, in the site layout, and served on the site
# host when one is configured (SITE_HOST). Its absolute links point into the app host.
module SitePage
  extend ActiveSupport::Concern

  included do
    allow_unauthenticated_access
    layout "site"
  end

  private
  def default_url_options
    site_host ? Rails.configuration.action_mailer.default_url_options : super
  end

  def site_host
    Rails.configuration.x.site_host
  end

  def site_request?
    site_host.in?([ nil, request.host ])
  end

  # Sends a request that reached the app host to the same page on the site host.
  def move_to_site_host
    redirect_to ActionDispatch::Http::URL.url_for(**default_url_options, host: site_host,
      path: request.path, params: request.query_parameters
    ), status: :moved_permanently, allow_other_host: true
  end
end
