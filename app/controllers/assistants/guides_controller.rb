# When and how an assistant uses memory, as Markdown it reads from the Copy prompt's link.
class Assistants::GuidesController < ApplicationController
  allow_unauthenticated_access

  def show
    expires_in 1.hour, public: true
  end
end
