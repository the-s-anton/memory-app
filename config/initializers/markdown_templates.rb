# Markdown views (*.md.erb, such as /setup.md and /guide.md) are read by assistants as plain text,
# so ERB output must not be HTML-escaped there, as it already isn't for text/plain views.
ActiveSupport.on_load(:action_view) do
  ActionView::Template::Handlers::ERB.escape_ignore_list |= [ Mime[:md].to_s ]
end
