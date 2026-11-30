module MemoriesHelper
  SEARCH_MATCH_LABELS = {
    "exact" => "Exact match",
    "both" => "Keyword and meaning",
    "keyword" => "Keyword",
    "semantic" => "Meaning"
  }.freeze
  CHANGE_ORIGIN_LABELS = {
    "mcp" => "an assistant",
    "chat" => "the in-app chat",
    "web" => "the web editor",
    "maintenance" => "nightly maintenance"
  }.freeze
  HIGHLIGHT = /#{Memory::HIGHLIGHT_START}(.+?)#{Memory::HIGHLIGHT_STOP}/

  # Renders a page's Markdown with its [[references]] linked to resolved pages; raw HTML
  # in the page is dropped by Commonmarker and the output is sanitized again.
  def memory_content_html(memory, links)
    targets = links.index_by(&:target_slug)
    markdown = memory.content.gsub(Memory::Linkable::REFERENCE) do |reference|
      link = targets[Memory.slugify($1)]
      link ? "[#{$1}](#{account_memory_path(memory.account, link.target)})" : reference
    end

    sanitize Commonmarker.to_html(markdown)
  end

  def memory_kind_badge(memory)
    tag.span memory.kind.humanize,
      class: "rounded-full bg-slate-100 px-2 py-0.5 text-xs font-medium text-slate-700"
  end

  # The snippet as escaped text with the search's highlighted words in <mark>.
  def search_snippet_html(snippet)
    ERB::Util.html_escape(snippet).gsub(HIGHLIGHT) do
      "<mark class=\"rounded-sm bg-amber-100 text-slate-900\">#{$1}</mark>"
    end.html_safe
  end
end
