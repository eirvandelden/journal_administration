# Chrome 158 and Edge 158 reject the "*" origin that Capybara 3.40.0 sends from `reset!`
# ("invalid argument: * is not a valid URL"). Clear the cookies instead.
# localStorage is no longer cleared between tests, because clearing it needs a page origin.
# Remove once Capybara ships a fix: teamcapybara/capybara#2865, #2867, #2868.
module ChromeResetWithoutWildcardOrigin
  private

  #: (String, ?Hash[Symbol, untyped]) -> untyped
  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
Capybara::Selenium::Driver::EdgeDriver.prepend(ChromeResetWithoutWildcardOrigin)
