module ApplicationHelper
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
