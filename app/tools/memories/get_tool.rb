# fetch's name before 2026-12-02, taking a slug. Connectors set up earlier may still call it, so it
# answers the same way, but it isn't listed: assistants only learn the new name.
class Memories::GetTool < Memories::FetchTool
  input_schema(
    properties: {
      slug: { type: "string" }, timeline_cursor: { type: "string" }, account: { type: "string" }
    },
    required: %w[ slug ]
  )

  class << self
    private
    def respond(slug:, **arguments)
      super(id: slug, **arguments)
    end
  end
end
