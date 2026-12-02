# How an assistant copies the skills it already has into an account, as Markdown it reads from
# the Skills page's Copy prompt.
class Assistants::SkillsImportsController < ApplicationController
  allow_unauthenticated_access

  def show
    expires_in 1.hour, public: true
  end
end
