class Skills::GetTool < ApplicationTool
  title "Load a skill"
  description <<~TEXT.squish
    Load one skill as its SKILL.md: steps for a task, written by the user's team. The server's
    instructions list the skills there are. Load the matching skill before starting the task and
    follow its steps.
  TEXT
  input_schema(
    properties: {
      name: { type: "string", description: "The skill's name, as the list shows it" },
      account: {
        type: "string",
        description: "The account's name or id, when more than one account has this skill"
      }
    },
    required: %w[ name ]
  )
  output_schema(
    type: "object",
    properties: {
      name: { type: "string" },
      description: { type: "string" },
      category: { type: "string" },
      account: { type: "string" },
      skill_md: { type: "string", description: "The skill as a SKILL.md file" },
      hint: { type: "string", description: "What to do next" }
    },
    required: %w[ name description category account skill_md hint ]
  )
  annotations(read_only_hint: true, open_world_hint: false)

  class << self
    private
    def respond(memberships:, name:, **)
      accounts = memberships.map(&:account)
      skills = Skill.where(account: accounts, name: Skill.normalize_value_for(:name, name)).to_a

      if skills.empty?
        catalog = Skill.catalog_for(accounts)
        refuse("No skill is named #{name.inspect}. " +
          (catalog ? "Skills there are:\n#{catalog}" : "No account here has skills yet.")
              )
      elsif skills.many?
        holders = accounts.select { |account| account.id.in?(skills.map(&:account_id)) }
        refuse("#{holders.map(&:name).join(", ")} each have a skill #{name.inspect}. " \
          "Pass `account` to choose one."
              )
      else
        skill = skills.sole
        account = accounts.find { |reached| reached.id == skill.account_id }
        hint = "Follow these steps now. Where they say to check memory, search it first. " \
          "To change them for this team, call skills_save with the name #{skill.name} and " \
          "account #{account.name}."
        reply("#{skill.skill_md}\n#{hint}", {
          name: skill.name,
          description: skill.description,
          category: skill.category,
          account: account.name,
          skill_md: skill.skill_md,
          hint: hint
        }
        )
      end
    end
  end
end
