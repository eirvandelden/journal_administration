# Chrome 158 rejects the "*" origin that Capybara 3.40.0 sends from `reset!`
# ("invalid argument: * is not a valid URL"). Clear the cookies instead.
# Remove once Capybara ships a fix: teamcapybara/capybara#2865, #2867, #2868.
module ChromeResetWithoutWildcardOrigin
  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
