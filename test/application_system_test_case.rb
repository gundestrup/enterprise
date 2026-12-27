# frozen_string_literal: true

require "test_helper"
require "selenium-webdriver"
require "capybara/selenium/driver_specializations/chrome_driver"

# Capybara 3.40 resets Chrome with origin "*", which current Chrome rejects.
# Clearing the cookies is enough here; remove this once Capybara is fixed.
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  private def execute_cdp(cmd, params = {})
    cmd == "Storage.clearDataForOrigin" ? super("Network.clearBrowserCookies") : super
  end

  # Chrome calls an element that went away with its page an unknown error ("Node with
  # given id does not belong to the document"). Look for it again, as for a stale one.
  def invalid_element_errors
    super | [ Selenium::WebDriver::Error::UnknownError ]
  end
end)

# Real clicks in headless Chrome, through every main action and its message.
# Edge cases and permissions belong in controller and integration tests.
class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include Warden::Test::Helpers

  # Icon buttons are found by their aria-label.
  Capybara.enable_aria_label = true
# The default two seconds is too short on a busy machine or CI runner.
Capybara.default_max_wait_time = 10

  # A few browsers. Rails would start one per processor, which made these slow
  # and unreliable. PARALLEL_WORKERS overrides it.
  parallelize(workers: [ Concurrent.processor_count, 4 ].min)

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 900 ] do |options|
    options.add_argument("--no-sandbox") if ENV["CI"]
    # For a Chromium that Selenium does not find itself; see also SE_CHROMEDRIVER.
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"]
    options.logging_prefs = { browser: "ALL" }
  end

  # A script error or a blocked resource fails the test that caused it.
  teardown do
    Warden.test_reset!
    errors = page.driver.browser.logs.get(:browser).select { it.level == "SEVERE" }.map(&:message)
    # A form that is shown again with its errors answers 422 on purpose.
    errors.reject! { it.include?("status of 422") }
    assert_empty errors, "browser console errors"
  end

  def assert_flash(message)
    assert_selector ".notification[role=alert]", text: message
  end

  # Without the form: quicker, and enough unless signing in is what is tested.
  def sign_in_as(user)
    login_as user, scope: :user
    visit root_path
    assert_selector "#user-menu-button"
  end

  def sign_in_through_form(user)
    visit new_user_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: TestFactory::PASSWORD
    click_button "Log in"
    assert_selector "#user-menu-button"
  end

  def sign_in_admin
    @admin = create_user(role: :admin, confirmed_at: Time.current)
    sign_in_as @admin
  end
end
