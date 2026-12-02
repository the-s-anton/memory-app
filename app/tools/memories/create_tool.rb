# memories_save's name before 2026-12-02. Connectors set up earlier may still call it, so it saves
# the same way, but it isn't listed: assistants only learn the new name.
class Memories::CreateTool < Memories::SaveTool
  input_schema Memories::SaveTool.input_schema_value.to_h
  required_scope :write
end
