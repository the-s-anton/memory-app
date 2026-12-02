class Memories::IndexTool < ApplicationTool
  # Newest pages per account in the index an assistant reads; the rest are a search away. About
  # 40 tokens a line, so an index costs an assistant at most a few thousand tokens per account.
  LINES = 100

  title "List the newest memory pages"
  description <<~TEXT.squish
    What memory holds: the newest #{LINES} pages of each account this connection reaches, one
    `slug · kind · title · summary` line each, with each account's page count. To find something,
    use search instead.
  TEXT
  input_schema(
    properties: {
      account: { type: "string", description: "One account's name, to list only that account" }
    }
  )
  output_schema(
    type: "object",
    properties: {
      accounts: {
        type: "array",
        items: {
          type: "object",
          properties: {
            name: { type: "string" }, pages: { type: "integer" }, index: { type: "string" }
          },
          required: %w[ name pages index ]
        }
      },
      hint: { type: [ "string", "null" ], description: "What to do next, when anything" }
    },
    required: %w[ accounts ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, **)
      indexes = memberships.map(&:account).map do |account|
        {
          name: account.name,
          pages: account.memories_count,
          index: Memory.index_for(account, limit: LINES)
        }
      end
      hint = if indexes.any? { |index| index[:pages] > LINES }
        "Only the newest #{LINES} pages of each account are listed. Use search to find the others."
      end
      text = indexes.map do |index|
        if index[:index].empty?
          "#{index[:name]} has no pages yet."
        else
          wrap(:memory_index, index[:index], account: index[:name])
        end
      end
      reply([ *text, hint ].compact.join("\n\n"), { accounts: indexes, hint: })
    end
  end
end
