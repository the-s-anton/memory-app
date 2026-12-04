class Memories::ForgetTool < ApplicationTool
  # Other pages that still mention a forgotten fact, named in the reply.
  MENTION_LIMIT = 20

  title "Forget from memory"
  description <<~TEXT.squish
    Forget something only when the user asks you to. With `fact`, removes that text from the
    page, in the user's exact words as the page shows them: every sentence and list line holding
    it goes, including from the page's history. Without `fact`, deletes the whole page and its
    history. This can't be undone. Report what this returns, including other pages that still
    mention the fact, and offer to forget it there too.
  TEXT
  input_schema(
    properties: {
      slug: { type: "string", description: "The page's slug, as search or fetch shows it" },
      fact: {
        type: "string",
        minLength: Memory::FORGET_TEXT_MINIMUM,
        description: "Text to forget, copied from the page (one line). Omit to forget the page."
      },
      account: {
        type: "string",
        description: "The account's name or id, when more than one account has this slug"
      }
    },
    required: %w[ slug ]
  )
  output_schema(
    properties: {
      status: { type: "string", enum: %w[ forgotten ] },
      slug: { type: "string" },
      still_mentioned_on: { type: "array", items: { type: "string" } }
    },
    required: %w[ status slug ]
  )
  annotations(read_only_hint: false, destructive_hint: true, idempotent_hint: true,
    open_world_hint: false
  )
  required_scope :write

  class << self
    private
    def respond(memberships:, url_options:, origin:, readable:, slug:, fact: nil, **)
      memories = Memory.where(account_id: memberships.map(&:account_id), slug: slug).to_a
      if memories.empty?
        return refuse("No page has the slug #{slug.inspect}. Nothing was forgotten.")
      end
      if memories.many?
        return refuse("Several accounts have a page #{slug.inspect}. Pass `account` to choose one.")
      end

      memory = memories.sole
      membership = memberships.find { |candidate| candidate.account_id == memory.account_id }
      if fact.to_s.strip.empty?
        forget_page(memory, membership, origin)
      else
        forget_fact(memory, membership, origin, fact.strip, readable:)
      end
    end

    def forget_page(memory, membership, origin)
      memory.forget(by: membership, origin:)
      reply("Forgot the page #{memory.slug} and its history.",
        { status: "forgotten", slug: memory.slug }
      )
    end

    def forget_fact(memory, membership, origin, fact, readable:)
      if fact.length < Memory::FORGET_TEXT_MINIMUM
        refuse("Nothing was forgotten: give at least #{Memory::FORGET_TEXT_MINIMUM} characters.")
      elsif memory.title_contains?(fact)
        refuse("Nothing was forgotten: the page's title holds that text. To forget it, " \
          "forget the whole page (omit `fact`)."
              )
      elsif !memory.contains_text?(fact)
        refuse("Nothing was forgotten: #{memory.slug} doesn't contain that text on one line. " \
          "Copy it exactly from the page (fetch)."
              )
      else
        memory.forget_text(fact, by: membership, origin:)
        others = readable ? still_mentioned_on(memory, fact) : []
        reply([
          "Forgot it on #{memory.slug}, including the page's history.",
          ("Still mentioned on: #{others.join(", ")}." if others.any?)
        ].compact.join(" "),
          { status: "forgotten", slug: memory.slug, still_mentioned_on: others }
        )
      end
    end

    # A search over the account's pages, so only for a caller that may read them.
    def still_mentioned_on(memory, fact)
      memory.account.memories.containing(fact).where.not(id: memory.id).active
        .order(:slug).limit(MENTION_LIMIT).pluck(:slug)
    end
  end
end
