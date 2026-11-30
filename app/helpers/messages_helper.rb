module MessagesHelper
  # What a memories_create result says (see Memories::CreateTool), for the transcript.
  SaveOutcome = Data.define(:applied, :detail, :memory)
  APPLIED_SLUG = /\AApplied: \w+ (\S+)/
  OUTCOME_LABEL = /\A(Applied|Rejected|Pending): /
  OUTCOME_DETAIL_LENGTH = 300

  # An assistant reply's Markdown as sanitized HTML, with its [[slug]] citations linked to the
  # account's pages. Citations of pages that don't exist stay as written.
  def chat_reply_html(message)
    account = message.chat.account
    slugs = message.content.scan(Memory::Linkable::REFERENCE).flatten.map { |name| Memory.slugify(name) }
    pages = account.memories.where(slug: slugs).index_by(&:slug)
    markdown = message.content.gsub(Memory::Linkable::REFERENCE) do |reference|
      page = pages[Memory.slugify($1)]
      page ? "[#{$1}](#{account_memory_path(account, page)})" : reference
    end

    sanitize Commonmarker.to_html(markdown)
  end

  def memory_save_outcome(tool)
    text = (tool.tool_error_message || tool.content).to_s.squish
    slug = text[APPLIED_SLUG, 1]
    memory = tool.chat.account.memories.find_by(slug: slug) if slug

    if memory
      SaveOutcome.new(applied: true, detail: nil, memory: memory)
    else
      SaveOutcome.new(applied: false, memory: nil,
        detail: text.sub(OUTCOME_LABEL, "").truncate(OUTCOME_DETAIL_LENGTH)
      )
    end
  end
end
