class Memories::SaveTool < ApplicationTool
  # Pages named after a save as linked or similar, so the assistant can save there too.
  RELATED_LIMIT = 3
  # What an assistant can do about each rejection rule (Memory::Change#reject).
  REJECTION_HINTS = {
    "secret" => "Leave the secret out and save the rest.",
    "too_large" => "Split it into several saves, one subject each.",
    "declined" => "If the user confirms it is worth keeping, save again naming its subject " \
      "(a person, project, company or team) and where it came from.",
    "low_confidence" => "Save again naming the subject exactly, or pass target_slug from search.",
    "invalid_output" => "Try the same save once more.",
    "invalid_page" => "Try the same save once more.",
    "provider_error" => "Try the same save once more.",
    "provider_unavailable" => "Try again in a few minutes."
  }.freeze

  title "Save to memory"
  description <<~TEXT.squish
    Save durable facts the user stated or confirmed, about one subject per call, as Markdown;
    corrections too ("Jane left Acme"). No need to read the page first: the write checks decide
    whether it creates a page or updates one, and may reject it (for example a secret or an
    unclear subject). When you can use more than one account, name the one the facts belong to
    in `account`: personal facts in the personal account, a team's facts in that team's account.
    Tell the user what this returns: applied with the page's slug, or rejected with the reason.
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
        maxLength: Memory::Change::TARGET_SLUG_LIMIT,
        description: "The page these facts belong to, when you know it"
      },
      source_url: {
        type: "string",
        maxLength: Memory::Change::SOURCE_URL_LIMIT,
        description: "Where the facts came from (http or https URL)"
      },
      account: {
        type: "string",
        description: "The account to save to, by name or id; required when you can use several"
      }
    },
    required: %w[ markdown ]
  )
  output_schema(
    type: "object",
    properties: {
      status: { type: "string", enum: %w[ applied rejected pending ] },
      change: { type: "string" },
      slug: { type: "string" },
      title: { type: "string" },
      reason: { type: "string" },
      related: { type: "array", items: { type: "string" } },
      hint: { type: "string", description: "What to do next" }
    },
    required: %w[ status reason hint ]
  )
  annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false,
    open_world_hint: false
  )
  required_scope :write

  class << self
    private
    def respond(
      memberships:,
      origin:,
      assistant:,
      readable:,
      markdown:,
      target_slug: nil,
      source_url: nil,
      **
    )
      if memberships.many?
        return refuse("Nothing was saved. Name the account these facts belong to in `account`: " \
          "#{memberships.map { it.account.assistant_label }.join("; ")}."
                     )
      end

      membership = memberships.sole
      if Account::UsageDay.limit_reached?(membership.user_id, :saves)
        return refuse("Nothing was saved: this person's assistants reached their daily limit of " \
          "#{Account::UsageDay::DAILY_LIMITS.fetch(:saves)} saves. Tell the user and save " \
          "again tomorrow."
                     )
      end
      change = membership.account.memory_changes.submit(origin:, submitted_by: membership,
        markdown: markdown, target_slug: target_slug.presence, source_url: source_url.presence
      )
      count_usage([ membership ], assistant, saves: 1)
      readable ? outcome(change.reload) : write_only_outcome(change.reload)
    rescue ActiveRecord::RecordInvalid => error
      refuse("Rejected before any check ran: #{error.record.errors.full_messages.to_sentence}")
    end

    # Pages the write considered besides the one it wrote, then pages the written page links to.
    def related_slugs(change, memory)
      linked = memory.links.resolved.includes(:target).map(&:target)
      (change.considered_pages + linked).select(&:active?).without(memory).map(&:slug).uniq
        .first(RELATED_LIMIT)
    end

    # For a token that can't read: where the save went, without titles, other pages or the
    # writer's reasons, which describe pages the token may not see.
    def write_only_outcome(change)
      case change.status
      when "applied"
        reason = "Saved"
        hint = "Saved to #{change.memory.slug}."
        reply("Applied: #{change.kind} #{change.memory.slug}.\n#{hint}",
          { status: "applied", change: change.kind, slug: change.memory.slug, reason:, hint: }
        )
      when "rejected"
        reason = change.rejection_rule.humanize
        hint = "Nothing was saved. #{REJECTION_HINTS.fetch(change.rejection_rule, "")}".strip
        MCP::Tool::Response.new([ { type: "text", text: "Rejected: #{reason}\n#{hint}" } ],
          structured_content: { status: "rejected", reason:, hint: }, error: true
        )
      else
        outcome(change)
      end
    end

    def outcome(change)
      case change.status
      when "applied"
        memory = change.memory
        related = related_slugs(change, memory)
        hint = if related.any?
          "Saved to #{memory.slug}. Linked or similar pages: #{related.join(", ")}. If the fact " \
            "changes one of them too, save it there as well."
        else
          "Saved to #{memory.slug}."
        end
        reply("Applied: #{change.kind} #{memory.slug} (#{memory.title}). " \
          "#{change.decision_reason}\n#{hint}",
          {
            status: "applied",
            change: change.kind,
            slug: memory.slug,
            title: memory.title,
            reason: change.decision_reason,
            related:,
            hint:
          }
        )
      when "rejected"
        hint = "Nothing was saved. #{REJECTION_HINTS.fetch(change.rejection_rule, "")}".strip
        MCP::Tool::Response.new(
          [ { type: "text", text: "Rejected: #{change.decision_reason}\n#{hint}" } ],
          structured_content: { status: "rejected", reason: change.decision_reason, hint: },
          error: true
        )
      else
        hint = "It finishes within a few minutes; don't save it again."
        reply("Pending: the write checks are still running. #{hint}",
          { status: "pending", reason: "Still being checked", hint: }
        )
      end
    end
  end
end
