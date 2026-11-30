# The account's memory index as an MCP resource, for clients that load resources into context.
class Memories::IndexResource < MCP::Resource
  uri "memory://index"
  resource_name "memory_index"
  title "Memory index"
  description "Every active page in this account as `slug · kind · title · summary`, newest first"
  mime_type "text/plain"

  def self.contents(server_context:)
    [
      MCP::Resource::TextContents.new(uri: uri, mime_type: mime_type_value,
        text: Memory.index_for(server_context[:membership].account)
      )
    ]
  end
end
