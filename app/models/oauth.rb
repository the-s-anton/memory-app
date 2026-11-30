# Authorization for assistants connecting to an account's MCP server (Doorkeeper's tables).
module OAuth
  def self.table_name_prefix
    "oauth_"
  end
end
