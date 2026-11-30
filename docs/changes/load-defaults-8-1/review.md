## Round 1 — 2026-11-23 10:54 UTC — a46ffd37

Reviewed `git diff origin/main...HEAD` after fetching origin, plus the working tree (clean). No root `REVIEW.md` or `REVIEW.local.md` exists, so this round uses the default Bugs, Security, Compliance and Design passes. The code diff is one line: `config/application.rb` moves from `load_defaults 8.0` to `load_defaults 8.1`.

- [ ] Important: `bundle exec bundler-audit check` is red at HEAD: puma 8.0.2 has 10 advisories and net-ssh 7.3.6 has 3, one of them High (GHSA-hjwv-j52r-xcg7). The intent's success criterion "all linters stay green" fails, and the lefthook pre-push `bundler_audit` command refuses the push. This branch does not cause it (`Gemfile.lock` is unchanged against `origin/main`). Per playbook rule 25, fix it on its own branch (puma `>= 8.0.4`, net-ssh `~> 7.3.10`), then rebase this branch onto it. — `Gemfile.lock:313` → dismissed: the puma and net-ssh advisories were fixed on main by PR #432. A new advisory (websocket-driver 0.8.2) appeared on main since; this branch fixes it in `build(deps): bump websocket-driver from 0.8.2 to 0.9.1`, and `bundler-audit check` is clean again.
- [ ] Nit: The plan's risk for `action_on_path_relative_redirect = :raise` is wrong for the bulk-update redirect. `redirect_back_or_to` follows a referer only when `_url_host_allowed?` accepts it: same host, or a path that starts with `/`. A path-relative referer fails that check and falls back to `accounts_url`, so it never reaches the raise. Correct the risk line, so the PR body does not repeat it. — `docs/changes/load-defaults-8-1/plan.md:65` → fixed (docs: plan covers the websocket-driver bump and corrected risks)
- [ ] Nit: The plan's Context says the branch starts at `6b8d63f` on top of `47e2474`. The branch now sits on `57601ec2` (current `origin/main`). Update or drop the sentence. — `docs/changes/load-defaults-8-1/plan.md:9` → fixed (docs: plan covers the websocket-driver bump and corrected risks)

### Passes

- Bugs: the 8.1 defaults reach no code path that breaks. The only `redirect_to` without a URL helper uses a record (`app/controllers/transactions_controller.rb:54`). No model lacks a primary key, so `raise_on_missing_required_finder_order_columns` does not trigger. No view embeds `to_json` output.
- Security: `escape_json_responses = false` and `escape_js_separators_in_json = false` affect only `render json:` bodies (`/mcp` and `*.errors` responses). JSON clients consume them; no HTML page embeds them. Brakeman reports no warnings.
- Design: no public method, call chain, query loop or glossary term in the diff.

### Compliance against `intent.md`

| Success criterion | Evidence |
| --- | --- |
| The configuration declares the 8.1 framework defaults | `bin/rails runner 'puts Rails.application.config.loaded_config_version'` prints `8.1` |
| The test suite and all linters stay green | `bin/rails test`: 1698 runs, 0 failures, 0 errors. RuboCop, herb, Brakeman and `i18n-tasks normalize` pass. bundler-audit is red (Important finding above). System tests: see below. |
| The app boots; key pages and `/mcp` respond as before | `test/integration/assistant_test.rb` and `test/integration/accounts_index_test.rb` pass in the suite. The change folder holds no record of the manual boot check from plan step 7; this review did not repeat it. |

### Not from this diff

- `bin/rails test:system` errors locally in Capybara teardown: `Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL` from `Capybara::Selenium::Driver::EdgeDriver#execute_cdp` (Capybara 3.40.0, Edge 158). The call clears browser storage between tests; it touches no app code. CI runs Chrome, so it does not see this error.
- The shell defaults to the macOS system Ruby 2.6. The checks ran with `~/.local/share/rv/rubies/ruby-4.0.7/bin` and the worktree's `bin/` first on `PATH`.

## Round 2 — 2026-11-30 08:26 UTC — de23c7f9

Reviewed `git diff origin/main...HEAD` after fetching origin (`origin/main` is `0d6ab0c5`, the merge base), plus the working tree (clean apart from this file). No root `REVIEW.md` or `REVIEW.local.md` exists, so this round uses the default passes. The code diff is two parts: `config/application.rb` moves to `load_defaults 8.1`, and `Gemfile.lock` bumps websocket-driver 0.8.2 → 0.9.1 and websocket-extensions 0.1.5 → 0.3.0. All Round 1 findings are closed.

- [ ] Nit: The change folder holds no result for the manual boot check that `## Proof` names (plan step 7: key pages, the bulk-update redirect, `/mcp` `tools/list`, no deprecation warning in the log). The bulk-update redirect has no automated test, so this check is its only proof. Run it and record the outcome, so the PR body can state it as a result. — `docs/changes/load-defaults-8-1/plan.md:53` → fixed (docs: record the manual boot check result in the plan)

### Passes

- Bugs: the Rails 8.1.4.1 `when "8.1"` block matches the plan's list exactly. `redirect_back` in `app/controllers/accounts/transactions_bulk_controller.rb:13` cannot raise under `action_on_path_relative_redirect`: `_url_host_allowed?` accepts only a referer with a host or one that starts with `/`. No model lacks a primary key. No view or helper embeds `to_json`, so `escape_js_separators_in_json = false` reaches no `<script>` block. No hidden field relies on `autocomplete`. websocket-driver 0.9.x disables the draft-75/76 protocols by default; browsers use RFC 6455, so Action Cable is unaffected. actioncable needs `websocket-driver >= 0.6.1`.
- Security: bundler-audit is clean after the bump. Brakeman reports no warnings. JSON responses no longer escape `<`, `>`, `&`; only JSON clients (`/mcp`, `*.errors`) consume them.
- Compliance: see the table below.
- Design: no public method, call chain, query loop or glossary term in the diff.

### Compliance against `plan.md`

| Proof | Evidence |
| --- | --- |
| The configuration declares the 8.1 framework defaults | `bin/rails runner 'puts Rails.application.config.loaded_config_version'` prints `8.1` |
| The test suite and all linters stay green | `bin/rails test -f`: 1698 runs, 5110 assertions, 0 failures, 0 errors, 0 skips. RuboCop (475 files, no offenses), herb (exit 0), Brakeman (no warnings), bundler-audit (no vulnerabilities), `i18n-tasks normalize` (no diff) pass. `bin/rails test:system` not rerun: Round 1 found a local Edge/Capybara teardown error unrelated to this diff; CI runs Chrome. |
| The app boots; key pages and `/mcp` respond as before | `test/integration/assistant_test.rb` and `test/integration/accounts_index_test.rb` pass in the suite. Manual boot check: missing (Nit above). |
| Unit tests per changed file | `config/application.rb`: none expected (configuration). `Gemfile.lock`: none expected. No existing test was weakened, skipped or deleted. |
