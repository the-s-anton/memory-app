# Rails' exceptions_app (config/application.rb): error pages in the app's design. It never touches
# the database (no session lookup, no Inertia shell), so it still renders when that is what
# failed. If this controller itself fails, Rails falls back to a plain-text error.
class ErrorsController < ApplicationController
  PAGES = {
    400 => { title: "That request didn't make sense", message: "Check the address and try again." },
    404 => {
      title: "This page doesn't exist",
      message: "It may have moved, or you may not have access to it."
    },
    422 => {
      title: "That change was refused",
      message: "The page may be out of date. Go back, reload it and try again."
    },
    500 => {
      title: "Something went wrong",
      message: "It went wrong on our side, not yours. Try again in a minute."
    }
  }.freeze

  allow_unauthenticated_access
  # The failed request may have been a form post; its error page needs no token.
  skip_forgery_protection

  def show
    @status = PAGES.key?(status_code) ? status_code : 500

    respond_to do |format|
      format.html { render status: @status }
      format.any do
        render json: { error: Rack::Utils::HTTP_STATUS_CODES.fetch(@status) }, status: @status
      end
    end
  end

  private
  def status_code
    request.path_info.delete_prefix("/").to_i
  end
end
