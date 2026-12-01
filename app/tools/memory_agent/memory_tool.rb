# Base for the in-app chat's tools. Each one answers with its MCP tool's text (same name,
# description, arguments and data markers), run as the chat's membership, so the chat sees
# exactly what Claude or ChatGPT would through the account's connector.
class MemoryAgent::MemoryTool < RubyLLM::Tool
  class << self
    attr_reader :mcp_tool

    def answers_as(mcp_tool)
      @mcp_tool = mcp_tool
      description mcp_tool.description_value
      parameters input_schema
    end

    def tool_name
      mcp_tool.name_value
    end

    # The MCP tool's argument schema, without the dialect URI providers don't expect and without
    # `account`: a chat belongs to one account.
    def input_schema
      schema = mcp_tool.input_schema_value.to_h.except(:"$schema")
      schema.merge(properties: schema.fetch(:properties).except(:account))
    end
  end

  def initialize(membership)
    super()
    @membership = membership
  end

  def execute(**arguments)
    response = self.class.mcp_tool.answer(memberships: [ @membership ], url_options:, origin: :chat,
      arguments:
    )
    text = response.content.pluck(:text).join("\n\n")
    response.error? ? { error: text } : text
  end

  private
  def url_options
    Rails.configuration.action_mailer.default_url_options
  end
end
