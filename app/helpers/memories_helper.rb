module MemoriesHelper
  # Plain words for a change's state, the same ones Analytics uses.
  CHANGE_STATUS_LABELS = {
    "applied" => "Saved",
    "rejected" => "Turned away",
    "pending" => "Checking"
  }.freeze

  CHANGE_ORIGIN_LABELS = {
    "mcp" => "an assistant",
    "maintenance" => "nightly maintenance"
  }.freeze
  # Short names for filters and badges; CHANGE_ORIGIN_LABELS reads inside a sentence.
  CHANGE_ORIGIN_NAMES = {
    "mcp" => "Assistants",
    "maintenance" => "Nightly upkeep"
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

    format_page_sections(markdown_html(markdown))
  end

  # The writer's page conventions as formatted parts (app/prompts/memory_writer_agent): a fact's
  # "[category]" becomes a tag, its "[Source: ...]" or "([source](url))" a muted line under it,
  # a Timeline's "**date** | event" a dated event, and a section with no lines disappears. Runs on
  # sanitized HTML and only moves its text into elements with fixed classes.
  def format_page_sections(html, hide_empty: true)
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.css("li").each { |item| format_list_item(item) }
    fragment.css("h2").each do |heading|
      next unless hide_empty

      following = heading.next_element
      heading.remove if following.nil? || following.name.match?(/\Ah[1-6]\z/)
    end
    fragment.to_html.html_safe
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
      # Changes stored before sources were checked strictly may hold one URI can't parse.
      sources: sources.filter_map do |url|
        host = link_host(url) or next
        {
          url:,
          host:,
          path: URI(url).path.delete_prefix("/").presence,
          icon_path: site_icon_path(host)
        }
      end
    )
  end

  # Each version with what the change that replaced it did, newest first, for the History dialog.
  def memory_history_props(memory, open_version: nil)
    {
      open_version: open_version,
      created_label: l(memory.created_at, format: :long),
      versions: memory.history.map do |version, diff|
        change = version.change
        {
          id: version.id,
          kind_label: change ? change.kind.humanize : "Edit",
          origin_label: change && CHANGE_ORIGIN_LABELS.fetch(change.origin),
          reason: change && readable_references(change.decision_reason),
          created_at: version.created_at.iso8601,
          created_ago: time_ago(version.created_at),
          blocks: history_blocks(diff)
        }
      end
    }
  end

  # A change's diff as the formatted page: each run of added, removed or kept lines renders as
  # Markdown (tags, sources, timeline). Unchanged runs fold away, keeping the name of the section
  # a change falls in, and frontmatter rows ("title: ...") read one per line.
  def history_blocks(diff)
    runs = diff_without_frontmatter_fences(diff).chunk_while { |a, b| a.first == b.first }.to_a
    runs.each_with_index.flat_map do |run, index|
      change, lines = run.first.first, run.map(&:last)
      next [ history_block(change, lines) ] unless change == :unchanged

      heading = lines.reverse.find { |line| line.match?(SECTION_HEADING) } if runs[index + 1]
      [
        { change: "folded", lines: lines.size },
        ({ change: "section", label: heading.sub(SECTION_HEADING, "") } if heading)
      ].compact
    end
  end

  def search_props(search)
    {
      query: search.query,
      keyword_only: search.keyword_only?,
      results: search.results.map do |result|
        {
          memory: memory_item_props(result.memory),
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
    segments = plain_snippet(readable_references(snippet)).split(HIGHLIGHT_SPLIT)
    segments.each_slice(2).flat_map do |text, highlighted|
      [ { text: text, highlight: false }, ({ text: highlighted, highlight: true } if highlighted) ]
    end.compact.reject { |segment| segment[:text].empty? }
  end

  # Snippets are cut from the page's Markdown, so strip its markup and read headings as labels.
  def plain_snippet(text)
    text
      .sub(/\A[^\[\]\s]*\]\s*/, "")
      .gsub(/\s*\(?\[source\]\([^)]*\)?\)?/i, "")
      .gsub(/\[([^\]]*)\]\([^)]*\)?/, '\\1')
      .gsub(/(?:\A|\s)-\s+(?:\[[a-z_ ]+\]\s*)?/, " ")
      .gsub(/(?<=[^.!?:#\s])\s*(?=#+\s)/, ".")
      .gsub(/\s*#+\s+([A-Z][\w ]*?)(?=\s)/, ' \\1:')
      .gsub(/\*\*|__|`|\s\|(?=\s)/, "")
      .gsub(/\b[a-z]+(?:_[a-z]+)+\b/) { it.tr("_", " ") }
      .squish
  end

  def change_props(change)
    {
      id: change.id,
      status: change.status,
      status_label: CHANGE_STATUS_LABELS.fetch(change.status),
      kind: change.kind,
      kind_label: change.kind&.humanize,
      memory: (memory_link_props(change.memory) if change.memory),
      target_slug: change.target_slug,
      origin: change.origin,
      origin_label: CHANGE_ORIGIN_LABELS.fetch(change.origin),
      created_at: change.created_at.iso8601,
      created_ago: time_ago(change.created_at),
      reason: readable_references(change_reason(change)),
      submitted: (change.markdown.squish.truncate(160) if change.rejected? && change.memory.nil?),
      source_url: change.source_url,
      # Parsed here: the browser's URL parser throws on links Ruby's accepts (a port past 65535).
      source_host: (link_host(change.source_url) if change.source_url),
      version_path: (if change.version
                       account_memory_path(change.account_id, change.memory,
                         version: change.version.id
                       )
                     end)
    }
  end

  private
  # A rejection reason without its rule name ("secret: Looks like a key" reads "Looks like a key").
  def change_reason(change)
    return change.decision_reason unless change.rejection_rule

    change.decision_reason&.delete_prefix("#{change.rejection_rule}: ")
  end

  SECTION_HEADING = /\A#+\s+/

  def history_block(change, lines)
    markdown = readable_references(lines.join("\n"))
    html = format_page_sections(markdown_html(markdown), hide_empty: false)
    { change: change.to_s, html: html }
  end

  # The frontmatter's "---" fences drop out and each of its rows becomes its own paragraph.
  def diff_without_frontmatter_fences(diff)
    fences = diff.each_index.select { |index| diff[index].last == "---" }.first(2)
    return diff unless fences.size == 2 && diff[...fences.first].all? { |_, line| line.blank? }

    diff.each_with_index.filter_map do |(change, line), index|
      next if index <= fences.first || index == fences.last
      index < fences.last ? [ change, "#{line}\n" ] : [ change, line ]
    end
  end

  FACT_TAG = /\A\s*\[([^\]\n]{1,40})\]\s+/
  SOURCE_NOTE = /\s*\[Source:\s*([^\]\n]+)\]\s*\z/i
  TIMELINE_SEPARATOR = /\A\s*\|\s*/
  RELATION_NAME = /\A\s*([a-z]+(?:_[a-z]+)+)\s+/

  def format_list_item(item)
    format_source(item)
    first = item.children.first
    if first&.text? && first.content.match?(FACT_TAG)
      tag_name = first.content[FACT_TAG, 1]
      first.content = first.content.sub(FACT_TAG, "")
      item["class"] = "memory-fact"
      tag = item.document.create_element("span", tag_name, class: "memory-tag")
      first.add_previous_sibling(tag)
    elsif timeline_date?(first)
      format_timeline_event(item, first)
    elsif first&.text? && first.content.match?(RELATION_NAME)
      first.content = first.content.sub(RELATION_NAME) { $1.tr("_", " ") + " " }
    end
  end

  def site_icon_element(document, host)
    document.create_element("img", src: site_icon_path(host), alt: "", width: 16, height: 16,
      loading: "lazy", class: "memory-favicon"
    )
  end

  def timeline_date?(node)
    node&.name == "strong" && node.text.match?(/\A\d{4}-\d{2}-\d{2}\z/) &&
      node.next&.text? && node.next.content.match?(TIMELINE_SEPARATOR)
  end

  # "**2026-12-01** | event" becomes a <time> and the event beside it, in a timeline list.
  def format_timeline_event(item, date)
    date.next.content = date.next.content.sub(TIMELINE_SEPARATOR, "")
    time = item.document.create_element("time", date.text, datetime: date.text)
    event = item.document.create_element("div", class: "memory-event")
    date.remove
    item.children.each { |child| event.add_child(child) }
    item.add_child(time)
    item.add_child(event)
    item.parent["class"] = "memory-timeline"
  end

  # A trailing "[Source: who via where, date]" or "([source](url))" moves to a muted line.
  def format_source(item)
    last = item.children.last
    source = item.document.create_element("span", class: "memory-source")
    if last&.text? && last.content.match?(SOURCE_NOTE)
      source.content = last.content[SOURCE_NOTE, 1].strip
      last.content = last.content.sub(SOURCE_NOTE, "")
    elsif last&.text? && last.content.strip == ")" && (link = last.previous)&.name == "a" &&
        link.previous&.text? && link.previous.content.end_with?("(")
      link.previous.content = link.previous.content.delete_suffix("(").rstrip
      last.remove
      link["target"] = "_blank"
      link["rel"] = "noopener noreferrer"
      host = link_host(link["href"]).to_s
      link.content = host if link.text.strip.casecmp?("source")
      link.prepend_child(site_icon_element(item.document, host)) if host.present?
      source.add_child(link)
    else
      return
    end
    item.add_child(source)
  end

  # The site a link points to, without "www."; nil when the address doesn't parse.
  def link_host(url)
    URI(url).host.to_s.delete_prefix("www.").presence
  rescue URI::InvalidURIError
    nil
  end
end
