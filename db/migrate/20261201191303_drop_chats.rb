# The in-app chat is gone: people reach memory through MCP only (Anton, 2026-12-01). The model
# registry (ruby_llm_models) stays; the writer, merger and reranker use it.
class DropChats < ActiveRecord::Migration[8.1]
  def up
    drop_table :ruby_llm_tool_calls
    drop_table :ruby_llm_chat_files
    drop_table :ruby_llm_queued_messages
    drop_table :messages
    drop_table :chats
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
