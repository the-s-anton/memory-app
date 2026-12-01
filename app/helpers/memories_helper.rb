module MemoriesHelper
  SEARCH_MATCH_LABELS = {
    "exact" => "Exact match",
    "both" => "Keyword and meaning",
    "keyword" => "Keyword",
    "semantic" => "Meaning"
  }.freeze
  CHANGE_ORIGIN_LABELS = {
    "mcp" => "an assistant",
    "chat" => "the old in-app chat",
    "web" => "the web editor",
    "maintenance" => "nightly maintenance"
  }.freeze
  # Short names for filters and badges; CHANGE_ORIGIN_LABELS reads inside a sentence.
  CHANGE_ORIGIN_NAMES = {
    "mcp" => "Assistant",
    "chat" => "Chat",
    "web" => "Web editor",
    "maintenance" => "Maintenance"
  }.freeze
  # Splitting on this keeps the highlighted words as every other part.
  HIGHLIGHT_SPLIT = /#{Memory::HIGHLIGHT_START}(.+?)#{Memory::HIGHLIGHT_STOP}/

  # Renders a page's Markdown with its [[references]] linked to resolved pages; raw HTML
  # in the page is dropped by Commonmarker and the output is sanitized again.
  def memory_content_html(memory, links)
    targets = links.index_by(&:target_slug)
    markdown = memory.content.gsub(Memory::Linkable::REFERENCE) do |reference|
      link = targets[Memory.slugify($1)]
      link ? "[#{$1}](#{account_memory_path(memory.account_id, link.target)})" : reference
    end

    sanitize Commonmarker.to_html(markdown)
  end

  # Plain text shown outside a page (summaries, snippets, reasons) reads [[acme]] as acme.
  def readable_references(text)
    text&.gsub(Memory::Linkable::REFERENCE, '\\1')
  end

  # A page as a row in a list or a search result.
  def memory_item_props(memory)
    {
      id: memory.id,
      title: memory.title,
      slug: memory.slug,
      kind: memory.kind,
      kind_label: memory.kind.humanize,
      summary: readable_references(memory.summary),
      updated_at: memory.updated_at.iso8601,
      updated_ago: time_ago(memory.updated_at),
      path: account_memory_path(memory.account_id, memory)
    }
  end

  def memory_link_props(memory)
    { title: memory.title, path: account_memory_path(memory.account_id, memory) }
  end

  def memory_page_props(memory, links:, unresolved_links:, backlinks:, sources:)
    memory_item_props(memory).merge(
      aliases: memory.aliases,
      archived: memory.archived?,
      merged_into: (memory_link_props(memory.merged_into) if memory.merged_into),
      content_html: memory_content_html(memory, links),
      links: links.map do |link|
        {
          relation: link.relation.humanize(capitalize: false),
          memory: memory_link_props(link.target)
        }
      end,
      unresolved_links: unresolved_links.map do |link|
        { relation: link.relation.humanize(capitalize: false), slug: link.target_slug }
      end,
      backlinks: backlinks.map do |link|
        {
          relation: link.relation.humanize(capitalize: false),
          memory: memory_link_props(link.source)
        }
      end,
      sources: sources,
      paths: memory_paths(memory)
    )
  end

  def memory_paths(memory)
    {
      show: account_memory_path(memory.account_id, memory),
      edit: edit_account_memory_path(memory.account_id, memory),
      history: account_memory_versions_path(memory.account_id, memory),
      download: account_memory_path(memory.account_id, memory, format: :md)
    }
  end

  def search_props(search)
    {
      query: search.query,
      keyword_only: search.keyword_only?,
      results: search.results.map do |result|
        {
          memory: memory_item_props(result.memory),
          match_label: SEARCH_MATCH_LABELS.fetch(result.match),
          snippet: snippet_segments(result.snippet),
          neighbours: result.neighbours.map do |neighbour|
            {
              direction: neighbour.direction,
              relation: neighbour.relation.humanize(capitalize: false),
              memory: memory_link_props(neighbour.memory)
            }
          end
        }
      end
    }
  end

  # The snippet split into plain and highlighted runs, so the page renders <mark> without HTML.
  def snippet_segments(snippet)
    segments = readable_references(snippet).split(HIGHLIGHT_SPLIT)
    segments.each_slice(2).flat_map do |text, highlighted|
      [ { text: text, highlight: false }, ({ text: highlighted, highlight: true } if highlighted) ]
    end.compact.reject { |segment| segment[:text].empty? }
  end

  def change_props(change)
    {
      id: change.id,
      status: change.status,
      status_label: change.status.humanize,
      kind: change.kind,
      kind_label: change.kind&.humanize,
      memory: (memory_link_props(change.memory) if change.memory),
      target_slug: change.target_slug,
      origin: change.origin,
      origin_label: CHANGE_ORIGIN_LABELS.fetch(change.origin),
      created_at: change.created_at.iso8601,
      created_ago: time_ago(change.created_at),
      reason: readable_references(change.decision_reason),
      submitted: (change.markdown.squish.truncate(160) if change.rejected? && change.memory.nil?),
      source_url: change.source_url,
      version_path: (if change.version
                       account_memory_version_path(change.account, change.memory,
                         change.version
                       )
                     end)
    }
  end

  def daily_count_props(daily_counts)
    daily_counts.map do |day, count|
      { date: day.iso8601, label: l(day, format: :short), count: count }
    end
  end
end
