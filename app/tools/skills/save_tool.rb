class Skills::SaveTool < ApplicationTool
  title "Save a skill"
  description <<~TEXT.squish
    Add a skill to an account, or replace the account's skill of the same name, when the user
    asks to save steps for a task (for example the team's own way to review a pull request).
    Every member of the account gets it. Put team specifics such as the ticket tracker or chat
    channel in the steps, or tell the skill to look them up in memory. To import a skill from
    a link (such as a SKILL.md in Anthropic's or OpenAI's skills library), read the file, keep
    its steps as written, and pass the link as source_url with its licence.
  TEXT
  input_schema(
    properties: {
      name: {
        type: "string",
        maxLength: Skill::NAME_LIMIT,
        description: "Short lowercase name with hyphens, such as pr-review"
      },
      description: {
        type: "string",
        maxLength: Skill::DESCRIPTION_LIMIT,
        description: "What the skill does and when to use it, in one or two sentences"
      },
      category: { type: "string", enum: Skill::CATEGORIES.values },
      body: {
        type: "string",
        description: "The instructions in Markdown, without frontmatter, as long as they need"
      },
      source_url: {
        type: "string",
        maxLength: Skill::SOURCE_URL_LIMIT,
        description: "For an imported skill, the link to the SKILL.md it came from"
      },
      license: {
        type: "string",
        maxLength: Skill::LICENSE_LIMIT,
        description: "For an imported skill, its licence as the source states it, such as MIT"
      },
      account: {
        type: "string",
        description: "The account to save to, by name or id; required when you can use several"
      }
    },
    required: %w[ name description category body ]
  )
  output_schema(
    type: "object",
    properties: {
      name: { type: "string" },
      account: { type: "string" },
      hint: { type: "string", description: "What to do next" }
    },
    required: %w[ name account hint ]
  )
  annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true,
    open_world_hint: false
  )
  required_scope :write

  class << self
    private
    def respond(
      memberships:,
      assistant:,
      name:,
      description:,
      category:,
      body:,
      source_url: nil,
      license: nil,
      **
    )
      if memberships.many?
        return refuse("Nothing was saved. Pass `account` to name the account this skill " \
          "belongs to: #{account_names(memberships)}."
                     )
      end

      membership = memberships.sole
      # Skill saves share the person's daily save allowance: each keeps a version and reindexes.
      if Account::UsageDay.limit_reached?(membership.user_id, :saves)
        return refuse("Nothing was saved: this person's assistants reached their daily limit of " \
          "#{Account::UsageDay::DAILY_LIMITS.fetch(:saves)} saves. Tell the user and save " \
          "again tomorrow."
                     )
      end

      skill = membership.account.skills.save_from_assistant(creator: membership, name:,
        description:, category:, body:, source_url:, license:
      )
      count_usage([ membership ], assistant, saves: 1)
      hint = "Tell the user it is saved. Every member's assistants see it in their next " \
        "session and load it with skills_get."
      reply("Saved skill #{skill.name} to #{membership.account.name}. #{hint}",
        { name: skill.name, account: membership.account.name, hint: }
      )
    rescue ActiveRecord::RecordInvalid => error
      refuse("Nothing was saved: #{error.record.errors.full_messages.to_sentence}")
    end
  end
end
