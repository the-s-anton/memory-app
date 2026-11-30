# The in-app chat's assistant: the same three memory operations as the MCP server, run as the
# chat's membership. Instructions are applied at runtime, so each reply sees today's date.
class MemoryAgent < ApplicationAgent
  # Tool rounds per reply before RubyLLM stops a model that loops on tools.
  TOOL_ROUNDS = 10

  instructions persist: false,
    account_name: -> { chat.account.name },
    person: -> { chat.membership.user.email_address }
  tools do
    [ MemoryAgent::IndexTool, MemoryAgent::GetTool, MemoryAgent::CreateTool ].map do |tool|
      tool.new(chat.membership)
    end
  end
  tool_options rounds: TOOL_ROUNDS
end
