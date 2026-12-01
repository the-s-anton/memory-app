module MemoriesHelper
  SEARCH_MATCH_LABELS = {
    "exact" => "Exact match",
    "both" => "Keyword and meaning",
    "keyword" => "Keyword",
    "semantic" => "Meaning"
  }.freeze
  CHANGE_ORIGIN_LABELS = {
    "mcp" => "an assistant",
    "chat" => "the in-app chat (since removed)",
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
  CHANGE_STATUS_BADGES = {
    "applied" => :secondary,
    "rejected" => :destructive,
    "pending" => :outline
  }
    .freeze
  PAIR_OUTCOME_BADGES = { "merged" => :default, "related" => :secondary, "distinct" => :outline }
    .freeze
  CHART_HEIGHT = 100
  CHART_BAR_WIDTH = 8
  CHART_BAR_GAP = 2
  HIGHLIGHT_CLASSES = "rounded-sm bg-yellow-200 px-0.5 text-foreground dark:bg-yellow-500/30"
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
    badge memory.kind.humanize, variant: :outline
  end

  def change_status_badge(change)
    badge change.status.humanize, variant: CHANGE_STATUS_BADGES.fetch(change.status)
  end

  # The snippet as escaped text with the search's highlighted words in <mark>.
  def search_snippet_html(snippet)
    ERB::Util.html_escape(snippet).gsub(HIGHLIGHT) do
      "<mark class=\"#{HIGHLIGHT_CLASSES}\">#{$1}</mark>"
    end.html_safe
  end

  # Changes per day as SVG bars, one per day with its count as a tooltip; quiet days show a
  # baseline so the time axis stays readable.
  def activity_chart(daily_counts)
    peak = [ daily_counts.values.max, 1 ].max
    step = CHART_BAR_WIDTH + CHART_BAR_GAP
    label = "#{pluralize(daily_counts.values.sum, "change")} from " \
      "#{l(daily_counts.keys.first, format: :long)} to #{l(daily_counts.keys.last, format: :long)}"

    bars = daily_counts.each_with_index.map do |(day, count), index|
      height = count.zero? ? 1 : [ (count * (CHART_HEIGHT - 4) / peak.to_f).round(1), 3 ].max
      tag.rect x: index * step, y: CHART_HEIGHT - height, width: CHART_BAR_WIDTH, height: height,
        rx: 1, class: count.zero? ? "fill-muted" : "fill-chart-2 hover:fill-primary" do
        tag.title "#{l(day, format: :short)}: #{pluralize(count, "change")}"
      end
    end

    tag.div do
      tag.svg(safe_join(bars), id: "activity-chart", role: "img", aria: { label: label },
        viewBox: "0 0 #{daily_counts.size * step - CHART_BAR_GAP} #{CHART_HEIGHT}",
        preserveAspectRatio: "none", class: "h-40 w-full"
      ) +
        tag.div(class: "mt-2 flex justify-between text-xs text-muted-foreground") do
          tag.span(l(daily_counts.keys.first, format: :short)) + tag.span("Today")
        end
    end
  end
end
