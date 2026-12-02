class SiteIconsController < ApplicationController
  def show
    icon = SiteIcon.find(params[:name])
    return head :not_found unless icon

    expires_in SiteIcon::CACHE_FOR, public: true
    send_data icon.body, type: icon.content_type, disposition: :inline
  end
end
