class TermsOfServicesController < ApplicationController
  include SitePage

  before_action :move_to_site_host, unless: :site_request?

  def show
  end
end
