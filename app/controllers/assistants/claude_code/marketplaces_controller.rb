# The marketplace file `claude plugin marketplace add` reads: it lists our one plugin.
class Assistants::ClaudeCode::MarketplacesController < ApplicationController
  include Assistants::ClaudeCode::PluginScoped

  def show
    expires_in 1.hour, public: true
    render json: @plugin.marketplace(archive_url: claude_code_plugin_url)
  end
end
