class Memories::IndexTool < ApplicationTool
  # Newest pages per account in the index an assistant reads; the rest are a search away. About
  # 40 tokens a line, so an index costs an assistant at most a few thousand tokens per account.
  LINES = 100
  ID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  title "List the newest memory pages"
  description <<~TEXT.squish
    What memory holds: the newest #{LINES} pages of each account this connection reaches, one
    `slug · kind · title · summary` line each, with each account's page count. Pass next_cursor
    back as cursor for the next pages, with the same filters. To find something, use search; to
    list every page a question asks about ("which customers are based in Berlin?"), filter by
    kind and a phrase the pages share, then fetch the ones whose lines don't settle it.
  TEXT
  input_schema(
    properties: {
      account: { type: "string", description: "One account's name, to list only that account" },
      kind: { type: "string", enum: Memory::KINDS.values, description: "Only pages of this kind" },
      mentioning: {
        type: "string",
        description: "Only pages holding this phrase (words matched in order, any word form)"
      },
      cursor: {
        type: "string",
        description: "The next_cursor of an earlier call, for the next pages"
      }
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
      next_cursor: { type: [ "string", "null" ], description: "Pass as cursor for the next pages" },
      hint: { type: [ "string", "null" ], description: "What to do next, when anything" }
    },
    required: %w[ accounts ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, cursor: nil, kind: nil, mentioning: nil, **)
      mentioning = mentioning.to_s.squish.presence
      unless cursor.to_s.strip.empty?
        positions = positions_from(cursor.strip) or
          return refuse("That cursor isn't one memories_index returned. Call it again without one.")
        memberships = memberships.select { |membership| positions.key?(membership.account_id) }
      end

      following = {}
      indexes = memberships.map(&:account).map do |account|
        index, last = Memory.index_page(account, limit: LINES, after: positions&.dig(account.id),
          kind:, mentioning:
        )
        following[account.id] = [ last.first.utc.iso8601(6), last.last ] if last
        { name: account.name, pages: account.memories_count, index: }
      end
      next_cursor = Base64.urlsafe_encode64(following.to_json, padding: false) if following.any?
      hint = if next_cursor
        "Listed #{LINES} pages of each account, newest first. For the next ones call " \
          "memories_index with cursor #{next_cursor.inspect}; to find something, use search."
      elsif positions
        "That was the end of the index."
      end
      text = indexes.map do |index|
        if index[:index].empty?
          "#{index[:name]} has no pages yet."
        else
          wrap(:memory_index, index[:index], account: index[:name])
        end
      end
      reply([ *text, hint ].compact.join("\n\n"), { accounts: indexes, next_cursor:, hint: })
    end

    # { account id => [updated_at, page id] } from a cursor, or nil when it isn't one we made.
    def positions_from(cursor)
      parsed = JSON.parse(Base64.urlsafe_decode64(cursor))
      return unless parsed.is_a?(Hash) && parsed.all? do |account_id, position|
        account_id.match?(ID) && position.is_a?(Array) && position.size == 2 &&
          position.all?(String) && position.last.match?(ID)
      end

      parsed.transform_values { |(updated_at, id)| [ Time.iso8601(updated_at), id ] }
    rescue ArgumentError, JSON::ParserError
      nil
    end
  end
end
