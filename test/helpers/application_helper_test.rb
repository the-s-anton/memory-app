require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "Markdown nested deeper than the HTML parser allows renders as plain text, not an error" do
    html = markdown_html("#{">" * 450} too deep <b>")

    assert_includes html, "too deep &lt;b&gt;"
  end
end
