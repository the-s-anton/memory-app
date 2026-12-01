require "test_helper"
require "capybara/selenium/driver"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Capybara 3.40 resets Chrome with Storage.clearDataForOrigin(origin: "*"), which
  # Chrome 158 rejects as an invalid URL. Clear the app server's origin instead,
  # the only origin system tests visit.
  module ChromeOriginReset
    def execute_cdp(command, **params)
      return super unless command == "Storage.clearDataForOrigin" && params[:origin] == "*"

      super(command, **params, origin: Capybara.current_session.server.base_url)
    end
  end
  Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeOriginReset)

  # Icon buttons in the design system are named by aria-label.
  Capybara.enable_aria_label = true

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ] do |options|
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"]
  end
end
