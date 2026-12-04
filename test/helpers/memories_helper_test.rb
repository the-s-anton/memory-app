require "test_helper"

class MemoriesHelperTest < ActionView::TestCase
  include ApplicationHelper

  test "facts, sources and timeline render as formatted parts; empty sections hide" do
    memory = accounts(:ada_personal).memories.build(body: <<~MARKDOWN)
      ---
      title: Jane Doe
      kind: person
      ---
      Jane runs sales.

      ## Facts
      - [role] VP Sales at Quillstone. [Source: ada via an assistant over MCP, 2026-12-01]
      - [funding] Raised a seed round. ([source](https://example.com/news))

      ## Relations

      ## Timeline
      - **2026-12-01** | Became VP Sales at Quillstone. [Source: ada via the web editor, 2026-12-01]
    MARKDOWN

    html = Nokogiri::HTML.fragment(memory_content_html(memory, []))

    fact = html.at_css("li.memory-fact")
    assert_equal "role", fact.at_css(".memory-tag").text
    assert_equal "ada via an assistant over MCP, 2026-12-01", fact.at_css(".memory-source").text
    assert_no_match(/\[role\]|\[Source/, fact.text)
    assert_equal "https://example.com/news",
      html.css("li.memory-fact .memory-source a").sole["href"]
    assert_equal site_icon_path("example.com"),
      html.css("li.memory-fact .memory-source a img.memory-favicon").sole["src"],
      "a source link shows its site's icon, served by us"

    assert_equal [ "Facts", "Timeline" ], html.css("h2").map(&:text),
      "an empty Relations section is hidden"

    event = html.at_css("ul.memory-timeline li")
    assert_equal "2026-12-01", event.at_css("time")["datetime"]
    assert_equal "Became VP Sales at Quillstone.",
      event.at_css(".memory-event").xpath("text()").text.strip
    assert_equal "ada via the web editor, 2026-12-01",
      event.at_css(".memory-event .memory-source").text
    assert_no_match(/\|/, event.text)
  end

  test "a relation reads as words" do
    memory = accounts(:ada_personal).memories.build(body: <<~MARKDOWN)
      ---
      title: Jane Doe
      kind: person
      ---
      ## Relations
      - works_at [[acme]]
    MARKDOWN

    html = Nokogiri::HTML.fragment(memory_content_html(memory, []))

    assert_match(/\Aworks at /, html.at_css("li").text)
  end

  test "a search snippet reads as plain text, not Markdown" do
    hit = "#{Memory::HIGHLIGHT_START}acme#{Memory::HIGHLIGHT_STOP}"
    snippet = "funding] Quillstone raised a Series A. ([source](https://example.com/q)) " \
      "## Relations - works_at #{hit} ## Timeline - **2026-11-24** Joined [[acme]]."

    segments = snippet_segments(snippet)

    assert_equal "Quillstone raised a Series A. Relations: works at acme. " \
      "Timeline: 2026-11-24 Joined acme.", segments.pluck(:text).join
    assert_equal [ "acme" ], segments.select { it[:highlight] }.pluck(:text)
  end

  test "a change's source host is parsed here, so a link the browser can't parse never reaches it" do
    change = accounts(:ada_personal).memory_changes.create!(origin: :mcp, status: :pending,
      markdown: "Jane runs sales.", source_url: "https://www.example.com:99999/notes")

    assert_equal "example.com", change_props(change)[:source_host]
  end
end
