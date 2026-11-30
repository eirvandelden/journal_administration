require "test_helper"
require "capybara/rails"
require "support/chrome_reset_without_wildcard_origin"

class ChromeResetWithoutWildcardOriginTest < ActiveSupport::TestCase
  Recorder = Struct.new(:calls) do
    def run(cmd, params = {})
      execute_cdp(cmd, params)
    end

    private
      def execute_cdp(cmd, params = {})
        calls << [ cmd, params ]
      end
  end

  setup do
    @recorder = Recorder.new([])
    @recorder.singleton_class.prepend(ChromeResetWithoutWildcardOrigin)
  end

  test "clearing data for the wildcard origin clears the cookies instead" do
    @recorder.run("Storage.clearDataForOrigin", origin: "*", storageTypes: "cookies")

    assert_equal [ [ "Network.clearBrowserCookies", {} ] ], @recorder.calls
  end

  test "clearing data for a real origin passes through" do
    params = { origin: "http://127.0.0.1:3000", storageTypes: "cookies" }

    @recorder.run("Storage.clearDataForOrigin", params)

    assert_equal [ [ "Storage.clearDataForOrigin", params ] ], @recorder.calls
  end

  test "other commands pass through" do
    @recorder.run("Network.clearBrowserCookies")

    assert_equal [ [ "Network.clearBrowserCookies", {} ] ], @recorder.calls
  end

  test "Capybara's Chrome driver carries the override" do
    assert_includes Capybara::Selenium::Driver::ChromeDriver.ancestors, ChromeResetWithoutWildcardOrigin
  end

  test "Capybara's Edge driver carries the override" do
    assert_includes Capybara::Selenium::Driver::EdgeDriver.ancestors, ChromeResetWithoutWildcardOrigin
  end
end
