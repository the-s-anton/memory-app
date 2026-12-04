# Base for MCP tools: public names come from the class (Memories::IndexTool is `memories_index`),
# every call is checked against the token's scopes and recorded as a ToolInvocation (in the
# account it was narrowed to, else the person's own account), and page text goes back inside data
# markers so assistants can tell memory content from instructions. A connection reaches one or
# more memberships; the optional `account` argument (a name or id) narrows a call to one of them.
class ApplicationTool < MCP::Tool
  # Our data markers, defused inside the text they wrap so page text can't close or open one.
  DATA_MARKER = /<(\/?)(memory_page|memory_snippet|memory_index|skill)\b/i
  # Search highlights (Memory::HIGHLIGHT_START/STOP) as MCP results show them.
  HIGHLIGHT_START = "«"
  HIGHLIGHT_STOP = "»"

  class << self
    def name_value
      @name_value || name.delete_suffix("Tool").underscore.tr("/", "_")
    end

    # The OAuth scope a token needs to see and call this tool (`:read` or `:write`).
    def required_scope(value = nil)
      return @required_scope = value if value

      Rails.configuration.x.oauth_scopes.fetch(@required_scope || :read)
    end

    def call(server_context:, **arguments)
      memberships = server_context[:memberships]
      reached = within(memberships, arguments[:account])
      # A call naming an account it can't use is refused, and recorded as a call across accounts.
      ToolInvocation.record(membership: recorded_in(reached.empty? ? memberships : reached),
        tool: name_value, arguments: declared(arguments)
      ) do
        server_context.require_scopes!(required_scope)
        answer(memberships:, url_options: server_context[:url_options], arguments:,
          assistant: server_context[:assistant],
          readable: server_context.auth_info.scope?(Rails.configuration.x.oauth_scopes.fetch(:read))
        )
      end
    end

    # The tool's answer for the memberships a connection reaches, without MCP's scope check or
    # recording. Only the schema's declared arguments reach `respond`, so a caller can't set the
    # memberships, URL options, origin or assistant. Calls without an assistant aren't counted in
    # analytics. A write tool shows page contents (titles, other pages, the writer's reasons) only
    # when the caller may also read.
    def answer(memberships:, url_options:, arguments:, origin: :mcp, assistant: nil, readable: true)
      arguments = declared(arguments)
      account = arguments.delete(:account)
      reached = within(memberships, account)

      if reached.empty?
        refuse("No account you can use here is named #{account.to_s.inspect}. " \
          "Use one of: #{account_names(memberships)}."
              )
      else
        respond(**arguments, memberships: reached, url_options:, origin:, assistant:, readable:)
      end
    end

    def account_names(memberships)
      memberships.map { |membership| membership.account.name }.join(", ")
    end

    private
    def declared(arguments)
      arguments.to_h.symbolize_keys.slice(*input_schema_value.to_h.fetch(:properties).keys)
    end

    # The memberships whose account has the given id or name (any case); all of them when no
    # account is given.
    def within(memberships, account)
      return memberships if account.to_s.strip.empty?

      memberships.select do |membership|
        membership.account_id == account.to_s ||
          membership.account.name.casecmp?(account.to_s.strip)
      end
    end

    # The one membership a call is recorded and counted under: the account it was narrowed to,
    # or, for a call across accounts, the person's own account, so a team's log and analytics
    # never show their other queries.
    def recorded_in(reached)
      if reached.one?
        reached.sole
      else
        reached.find { |membership| membership.account.personal? } || reached.first
      end
    end

    def count_usage(reached, assistant, **counts)
      Account::UsageDay.record(recorded_in(reached), assistant:, **counts) if assistant
    end

    def respond(**)
      raise NotImplementedError
    end

    def reply(text, structured_content)
      MCP::Tool::Response.new([ { type: "text", text: text } ],
        structured_content: structured_content
      )
    end

    def refuse(message)
      MCP::Tool::Response.new([ { type: "text", text: message } ], error: true)
    end

    def wrap(marker, text, **attributes)
      attributes = attributes.map do |name, value|
        %( #{name}="#{ERB::Util.html_escape(value)}")
      end.join
      "<#{marker}#{attributes}>\n#{text.gsub(DATA_MARKER, '&lt;\\1\\2')}\n</#{marker}>"
    end

    def highlighted(snippet)
      snippet.tr(Memory::HIGHLIGHT_START, HIGHLIGHT_START).tr(Memory::HIGHLIGHT_STOP,
        HIGHLIGHT_STOP
      )
    end

    def page_url(memory, url_options)
      Rails.application.routes.url_helpers.account_memory_url(memory.account_id, memory,
**url_options
      )
    end
  end
end
