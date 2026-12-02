# The plugin archive Claude Code downloads when it installs from our marketplace.
class Assistants::ClaudeCode::PluginsController < ApplicationController
  include Assistants::ClaudeCode::PluginScoped

  def show
    expires_in 1.hour, public: true
    send_data @plugin.archive, type: :zip, filename: "#{@plugin.name}.zip"
  end
end
