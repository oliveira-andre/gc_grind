require "test_helper"
require "capybara/selenium/driver"

# Chrome 159 rejects the "*" origin that Capybara 3.40 passes to Storage.clearDataForOrigin when it resets a
# browser session. With the default options that call is the only thing clearing cookies between tests, so clear
# them another way when it is refused. (It would also clear local storage, which the app does not use.)
module ClearCookiesWhenStorageWipeIsRefused
  private
    def execute_cdp(command, params = {})
      super
    rescue Selenium::WebDriver::Error::InvalidArgumentError
      raise unless command == "Storage.clearDataForOrigin"

      delete_all_cookies
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ClearCookiesWhenStorageWipeIsRefused)

# Keeps Puma's start-up banner out of the test output.
Capybara.server = :puma, { Silent: true }

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include ActionView::RecordIdentifier

  # The dev container sets SELENIUM_REMOTE_HOST: the browser then runs in the selenium service, not here.
  if ENV["SELENIUM_REMOTE_HOST"].present?
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ],
      options: { browser: :remote, url: "http://#{ENV["SELENIUM_REMOTE_HOST"]}:#{ENV["SELENIUM_PORT"]}" }

    # That browser is on another machine, so the test server must listen on the network and be addressed by IP.
    Capybara.server_host = "0.0.0.0"
    Capybara.always_include_port = true
    setup { Capybara.app_host = "http://#{IPSocket.getaddress(Socket.gethostname)}" }
  else
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ]
  end

  # Every test starts logged in as its profile, on that profile's board.
  setup { log_in }

  def log_in(as = profile)
    visit new_session_path
    within("#log-in") do
      fill_in "Username", with: as.username
      click_button "Log in"
    end
    assert_selector ".board"
  end

  # Sends a Chrome DevTools command. The local and the remote browser take it by different routes, and Capybara's
  # own (private) method knows both.
  def execute_cdp(command, **params)
    page.driver.send(:execute_cdp, command, params)
  end

  # Runs the block while no request to a character or a piece gets an answer, as if the app were not running.
  def without_answers
    execute_cdp("Network.enable")
    execute_cdp("Network.setBlockedURLs", urls: %w[ */characters/* */pieces/* ])
    yield
  ensure
    execute_cdp("Network.setBlockedURLs", urls: [])
  end

  # Runs the block in a window the size of a phone held upright, with a finger for a pointer.
  def on_a_phone(width: 390, height: 844)
    execute_cdp("Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 1, mobile: true)
    execute_cdp("Emulation.setTouchEmulationEnabled", enabled: true)
    yield
  ensure
    execute_cdp("Emulation.setTouchEmulationEnabled", enabled: false)
    execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  # Runs the block, then waits until the element matching css has been replaced by a Turbo Stream.
  def wait_for_rerender(css)
    page.execute_script("document.querySelector(arguments[0]).dataset.stale = '1'", css)
    yield
    assert_no_selector "#{css}[data-stale]"
  end
end
