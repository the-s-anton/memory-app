class Memories::CreateTool < ApplicationTool
  description <<~TEXT.squish
    Save durable facts the user stated or confirmed, about one subject per call, as Markdown.
    The write checks decide whether it creates a page or updates an existing one, and may
    reject it (for example a secret, a missing source or an unclear subject). When you can use
    more than one account, name the one the facts belong to in `account`: personal facts in the
    personal account, a team's facts in that team's account. Report what this returns: applied
    (with the page's slug) or rejected (with the reason). Never assume it saved.
  TEXT
  input_schema(
    properties: {
      markdown: {
        type: "string",
        maxLength: Memory::BODY_LENGTH_LIMIT,
        description: "Facts about one subject. Frontmatter may set title, kind and aliases."
      },
      target_slug: {
        type: "string",
        description: "The page these facts belong to, when you know it"
      },
      source_url: { type: "string", description: "Where the facts came from (http or https URL)" },
      account: {
        type: "string",
        description: "The account to save to, by name or id; required when you can use several"
      }
    },
    required: %w[ markdown ]
  )
  annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false,
    open_world_hint: false
  )
  required_scope :write

  class << self
    private
    def respond(
      memberships:,
      url_options:,
      origin:,
      assistant:,
      markdown:,
      target_slug: nil,
      source_url: nil
    )
      if memberships.many?
        return refuse("Nothing was saved. Name the account these facts belong to in `account`: " \
          "#{account_names(memberships)}."
                     )
      end

      membership = memberships.sole
      change = membership.account.memory_changes.submit(origin:, submitted_by: membership,
        markdown: markdown, target_slug: target_slug.presence, source_url: source_url.presence
      )
      count_usage([ membership ], assistant, saves: 1)
      outcome(change.reload, url_options)
    rescue ActiveRecord::RecordInvalid => error
      refuse("Rejected before any check ran: #{error.record.errors.full_messages.to_sentence}")
    end

    def outcome(change, url_options)
      case change.status
      when "applied"
        memory = change.memory
        reply("Applied: #{change.kind} #{memory.slug} (#{memory.title}). #{change.decision_reason}",
          {
            status: "applied",
            change: change.kind,
            slug: memory.slug,
            title: memory.title,
            url: page_url(memory, url_options),
            reason: change.decision_reason
          }
        )
      when "rejected"
        reply("Rejected: #{change.decision_reason}. Memory is unchanged.",
          { status: "rejected", reason: change.decision_reason }
        )
      else
        reply("Pending: the write checks are still running and will apply or reject it shortly.",
          { status: "pending", reason: "Still being checked" }
        )
      end
    end
  end
end
