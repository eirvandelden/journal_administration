# Review: fix-ci-main-red

No `REVIEW.md` or `REVIEW.local.md` exists; the reviewer's default passes ran (Bugs, Security, Compliance, Design).

## Round 1 — 2026-11-30T08:29Z — c89e1853

Checks run: `bin/rails test` 1702 runs green; `bin/rails test test/chrome_reset_without_wildcard_origin_test.rb` 4 runs green; `CI=1 bin/rails test:system` (headless Chrome 158) 37 runs green; `bin/rails test:system` (local default, headless Edge 158) 36 errors of 37; `bundle exec rubocop test/` clean; `bundle exec bundler-audit check --update` no vulnerabilities.

Compliance: Proof "`bin/bundler-audit` passes" → passes (websocket-driver 0.9.1). Proof "System tests pass" → passes on CI Chrome, fails on the local Edge driver (finding 1). Proof "A test proves the override avoids the `'*'` origin" → `test/chrome_reset_without_wildcard_origin_test.rb`. No existing test was weakened, skipped or deleted. Security: no new surface; the lock bump closes GHSA-pf93-24xc-xgxc.

- [ ] Important: The override is prepended only to `Capybara::Selenium::Driver::ChromeDriver`. `Capybara::Selenium::Driver::EdgeDriver#reset!` (capybara 3.40.0 `edge_driver.rb:54`) sends the same `origin: '*'`, and Edge 158 rejects it too. The default local run `bin/rails test:system` (the `:headless_edge` driver from `ApplicationSystemTestCase.driver_name`) errors 36 of 37 tests with `Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL`. Prepend the module to `EdgeDriver` as well, and extend the ancestry test to cover it. — `test/support/chrome_reset_without_wildcard_origin.rb:12` → fixed (test: apply the Capybara reset override to Edge and keep execute_cdp private)
- [ ] Nit: The replacement clears only cookies. Capybara's default `storageTypes` is `cookies,local_storage`, and with both `clear_*_storage` options `nil` it skips `clear_storage`, so localStorage now survives between system tests. No app code uses localStorage today, so nothing leaks yet; the comment and test name should say that localStorage is no longer cleared, or the override should also clear it. — `test/support/chrome_reset_without_wildcard_origin.rb:8` → fixed (test: apply the Capybara reset override to Edge and keep execute_cdp private)
- [ ] Nit: The module defines `execute_cdp` as public, which makes Capybara's private `ChromeDriver#execute_cdp` public on every Chrome driver instance. — `test/support/chrome_reset_without_wildcard_origin.rb:5` → fixed (test: apply the Capybara reset override to Edge and keep execute_cdp private)
- [ ] Nit: `execute_cdp` has no inline RBS signature, while other test helpers carry one (`test/test_helpers/view_menu.rb`). — `test/support/chrome_reset_without_wildcard_origin.rb:5` → fixed (test: apply the Capybara reset override to Edge and keep execute_cdp private)
- [ ] Nit: `plan.md` Design step 2 says the prepend overrides `reset!`; the code overrides `execute_cdp`. Update the plan's Design to match the built design. — `docs/changes/fix-ci-main-red/plan.md:11` → fixed (plan.md Design now names execute_cdp on the Chrome and Edge drivers)

## Round 2 — 2026-11-30T08:36Z — 3fe17ce3

Checks run: `bin/rails test` 1703 runs green; `bin/rails test test/chrome_reset_without_wildcard_origin_test.rb` 5 runs green; `bin/rails test:system` (local default, headless Edge) 37 runs green; `CI=1 bin/rails test:system` (headless Chrome) 37 runs green; `bundle exec rubocop` on the three touched Ruby files clean; `bundle exec bundler-audit check` no vulnerabilities.

Compliance: Proof "`bin/bundler-audit` passes" → passes (websocket-driver 0.9.1, websocket-extensions 0.3.0). Proof "System tests pass" → passes on both Edge and Chrome. Proof "A test proves the override avoids the `'*'` origin" → `test/chrome_reset_without_wildcard_origin_test.rb` (wildcard, real origin, other command, Chrome and Edge ancestry). No existing test was weakened, skipped or deleted. Security: no new surface; the override loads only from test support. Design: `execute_cdp` stays private and carries an inline RBS signature; it matches the private `execute_cdp(cmd, params = {})` in capybara 3.40.0 `chrome_driver.rb:95` and `edge_driver.rb:105`; `plan.md` Design matches the built design; no glossary `Avoid:` term is used.

Round 1 fixes verified in 3fe17ce3. Nothing found this round.
