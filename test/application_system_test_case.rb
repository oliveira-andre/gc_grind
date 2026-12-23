require "test_helper"
require "capybara/selenium/driver"

# Chrome 159 rejects the "*" origin that Capybara 3.40 passes when it resets a browser session, which errors
# every system test on teardown. The same reset has already cleared the cookies, so skip just that call.
module SkipRefusedStorageWipe
  private
    def execute_cdp(command, params = {})
      super
    rescue Selenium::WebDriver::Error::InvalidArgumentError
      raise unless command == "Storage.clearDataForOrigin"
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(SkipRefusedStorageWipe)

# Keeps Puma's start-up banner out of the test output.
Capybara.server = :puma, { Silent: true }

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include ActionView::RecordIdentifier

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ]

  # Runs the block, then waits until the element matching css has been replaced by a Turbo Stream.
  def wait_for_rerender(css)
    page.execute_script("document.querySelector(arguments[0]).dataset.stale = '1'", css)
    yield
    assert_no_selector "#{css}[data-stale]"
  end
end
