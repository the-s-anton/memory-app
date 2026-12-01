# How an assistant connects to memory, as Markdown it reads from the Copy prompt's link.
class Assistants::SetupsController < ApplicationController
  allow_unauthenticated_access

  def show
    expires_in 1.hour, public: true
  end
end
