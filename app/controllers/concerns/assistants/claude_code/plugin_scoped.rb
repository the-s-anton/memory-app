# Both plugin endpoints are public: the plugin holds no secret, and Claude Code signs in over
# OAuth when it first calls the server.
module Assistants::ClaudeCode::PluginScoped
  extend ActiveSupport::Concern

  included do
    allow_unauthenticated_access
    before_action :set_plugin
  end

  private
  def set_plugin
    @plugin = ClaudeCodePlugin.new(mcp_url: mcp_url, homepage: root_url,
      privacy_policy_url: privacy_policy_url, marketplace_url: claude_code_marketplace_url
    )
  end
end
