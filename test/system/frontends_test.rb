require "application_system_test_case"

class FrontendsTest < ApplicationSystemTestCase
  test "setup instructions work through the compiled TypeScript controller" do
    visit root_path
    assert_no_text "mise exec -- bin/setup --skip-server"
    button = find("button", text: "Show setup commands")
    assert_equal "false", button["aria-expanded"]
    button.click
    assert_text "mise exec -- bin/setup --skip-server"
    assert_equal "true", button["aria-expanded"]
    button.send_keys(:enter)
    assert_no_text "mise exec -- bin/setup --skip-server"
    assert_equal "false", button["aria-expanded"]
  end
  test "setup instructions stay inside the mobile viewport" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
      width: 390, height: 1000, deviceScaleFactor: 1, mobile: true
    )
    visit root_path
    click_on "Show setup commands"
    assert_equal 390, page.evaluate_script("window.innerWidth")
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 390
  end
end
