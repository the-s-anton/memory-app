module ApplicationHelper
  # Stored Markdown (a page, a skill, a diff) as sanitized HTML; raw HTML in it is dropped by
  # Commonmarker and the output is sanitized again. Nesting deeper than the HTML parser allows
  # (a line of hundreds of ">") makes Nokogiri raise, so such text shows as plain paragraphs.
  def markdown_html(markdown)
    sanitize(Commonmarker.to_html(markdown))
  rescue ArgumentError
    simple_format(ERB::Util.html_escape(markdown))
  end

  def time_ago(time)
    "#{time_ago_in_words(time)} ago"
  end

  # A pagy page as Previous/Next links for the design system's Pagination.
  def pagination_props(pagy)
    {
      page: pagy.page,
      last: pagy.last,
      previous_path: pagy.page_url(:previous),
      next_path: pagy.page_url(:next)
    }
  end
end
