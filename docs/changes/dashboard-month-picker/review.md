# Review: dashboard-month-picker

## Round 1 — 2026-11-19T15:05Z — 0ba78f15

No `REVIEW.md` or `REVIEW.local.md` exists at the repository root, so the default Bugs, Security, Compliance and Design passes apply.

Checks run on 0ba78f15 (Ruby 4.0.7 through rv):

- `bin/rails test`: 1187 runs, 1 error. The error is `AssistantTest#test_budget_status_reports_one_month_of_budget_for_a_whole_October`.
- `bin/rails test test/system/dashboard_filters_test.rb`: green.
- `bundle exec rubocop`: 4 `Locale/LiteralMessage` offenses in `app/models/transaction.rb`. This branch does not touch that file.
- herb-lint: clean. `i18n-tasks normalize`: no diff. Brakeman: no warnings.
- `bundler-audit check`: sqlite3 advisory (needs >= 2.10.2). Main already has the bump.

Compliance (intent acceptance criteria → test):

- October 2026 shows 1.480,00 → `test/integration/dashboard_test.rb` "October 2026 shows the stored monthly amount as the budget goal" (green).
- February 2026 equals October → "February 2026 shows the same budget goal as October 2026" (green).
- January to March is three times → "January to March 2026 shows three times the monthly budget goal" (green).
- "This year" in October is ten times, January to 31 October → "this year in October shows ten months of budget and January through October" and `test/models/dashboard_test.rb` "current_year in October counts a January debit and not a November one" (green).
- "Last year" is twelve times → "last year shows twelve months of budget" (green).
- No day field or label → "the filter form offers months and never a day" and "the filter form labels its fields with months" (green).
- Reversed months show the current month → "a to month before the from month shows the current month" (green).
- Old day links show the current month → "old links with days show the current month" (green).
- MCP for 1 to 31 October reports the monthly amount → `test/integration/assistant_test.rb` "budget_status reports one month of budget for a whole October" (red, see below).

Every test named in `plan.md`'s Proof list exists. The query-count, period-before-first-booking and two-query tests are in nested `Dashboard` test classes under shorter names. No existing test was skipped or deleted. Rewritten tests follow the plan's "Files that change" list.

- [ ] Important: The new MCP test is red from 2026-10-19 onward. It creates a fixed October 2026 budget but keeps the date-relative fixtures. The `active_budget` fixture now starts on 2026-10-19, so `Budget.create!` raises "End date must not overlap the next budget". The plan's test setup says fixed-month tests delete the `Budget` and `BudgetCategory` rows first, or use `travel_to`; this test does neither — `test/integration/assistant_test.rb:250` → fixed (Give the October MCP budget test its own budgets)
- [ ] Important: The current month without dates still counts days / 30. `Dashboard.new` with no arguments goes through `DateRange.from_filter(nil)`, which builds a plain `DateRange` through `new`, not a `MonthRange`. Verified: `DateRange.from_filter(nil).class` is `DateRange`. So `budget_status` with no dates ("Covers the current month") reports 1.529,33 for a 1.480,00 budget in any 31-day month. This breaks invariant 4 ("a span that is whole calendar months, from any caller, is a `MonthRange`") and the intent's "the MCP tool reports the same goal". On main, `MenuMap` also calls `Dashboard.new.budget_summary` for the budget hub tile, so after the rebase that tile disagrees with the dashboard too. No test covers the no-dates path — `app/models/dashboard.rb:17` → fixed (Count whole months for the current month with no dates)
- [ ] Important: The branch is based on main of 2026-10-22 and is far behind `origin/main`. Five files conflict: `GLOSSARY.md`, `app/models/dashboard.rb`, `app/views/dashboard/index.html.erb`, `test/integration/dashboard_test.rb` and `app/javascript/controllers/submit_on_change_controller.js`. Main already has an identical `submit_on_change_controller.js` (commit 87720547, used by the users role form), so this branch's copy is a duplicate to drop in the rebase. The rubocop offenses in `transaction.rb` and the sqlite3 advisory above come from the old base; main fixed both — `app/javascript/controllers/submit_on_change_controller.js:1` → fixed (rebased onto origin/main; the duplicate submit_on_change_controller.js is gone from the diff)
- [ ] Important: The new public methods have no inline RBS signature: `DateRange#days`, `DateRange#month_count`, `MonthRange.from_selection`, `MonthRange.spanning`, `MonthRange#month_count`, `Dashboard#selectable_months` and `DashboardHelper#month_options`. Also the new `date_range:` keyword on `Dashboard#initialize`. The plan's `### Signatures` gives each one a `#:` line. The implementation note says this repository's rubocop rejects `#:` comments, but main now carries them everywhere (add-inline-signatures, PR #413), including on `Dashboard`. After the rebase they fit — `app/models/month_range.rb:18` → fixed (Add inline type signatures to the month picker methods)
- [ ] Nit: `MONTH_FORMAT` accepts any four-digit year. `/dashboard?from_month=0001-01&to_month=2026-10` gives a 24,310-month period; `selectable_months` then widens to it and each select renders about 24,000 options. Only a signed-in user can send the request, but a sane year bound (for example the first booked month minus some years) would keep the page small — `app/models/month_range.rb:10` → fixed (Accept only years 2000 to 2099 in the month pickers)
- [ ] Nit: The view reads `@dashboard.date_range.start_date.to_date` and `@dashboard.date_range.end_date.to_date`, a chain through two objects. A `Dashboard` (or `DateRange`) method for the first and last month would keep the view on one object. The chain existed before this branch, but the new selects keep it — `app/views/dashboard/index.html.erb:18` → fixed (Let Dashboard name the first and last day of its period)
- [ ] Nit: `assert_goal_of` wraps its `text:` argument to column 0, which reads as a stray line — `test/integration/dashboard_test.rb:164` → fixed (Keep the assert_goal_of expectation on one line)

## Round 2 — 2026-12-02T13:34Z — 35b24032

Still no `REVIEW.md` or `REVIEW.local.md`; the default Bugs, Security, Compliance and Design passes apply.

Checks run on 35b24032 (Ruby 4.0.10 through rv):

- `bin/rails test`: 1745 runs, 0 failures, 0 errors, 0 skips.
- `bin/rails test test/system/dashboard_filters_test.rb`: 1 run, green.
- `bundle exec rubocop`: 480 files, no offenses. herb-lint: clean. `i18n-tasks normalize`: no diff.
- Brakeman: no warnings. `bundler-audit check`: no vulnerabilities.

Round 1 fixes, checked against the original failure:

- The October MCP test deletes the fixture budgets first and is green.
- `DateRange.from_filter(nil)` now returns a `MonthRange`; "budget_status without dates reports one month of budget for a 31-day month" covers the no-dates path, and `MenuMap`'s `Dashboard.new.budget_summary` gets the same whole month.
- The branch sits on main at d68d7d80 with no duplicate `submit_on_change_controller.js`.
- Every new public method and the `date_range:` keyword carry a `#:` signature.
- `MONTH_FORMAT` accepts only 2000 to 2099; "falls back to the current month for a year outside 2000 to 2099" covers it. Development data runs 2018 to 2026, so `selectable_months` never offers a year the picker refuses.
- The view reads `@dashboard.period_start` and `period_end`.
- `assert_goal_of` keeps `text: goal` on one line.

Security: the controller passes only `filter`, `from_month` and `to_month` into `MonthRange.from_selection`. A hash or array value fails `MONTH_FORMAT` or matches no quick filter, so it falls back to the current month.

Compliance: every Proof test still exists and is green. `DateRange#month_count` returns a `Rational`, where the plan's signature says `Float` (`days / 30.0`); the `Rational` matches the old `months_in_range` and keeps the goal exact, so it is no defect.

Base: `origin/main` moved 20 commits after the rebase (dependency bumps and `load_defaults 8.1`, PR #441). `git merge-tree` shows no conflict. `origin/dashboard-month-picker` still holds the pre-rebase branch, so a plain push is not a fast-forward: rebase onto `origin/main` and push with `--force-with-lease` (rule 20).

- [ ] Nit: `MonthRange::QUICK_FILTERS` is never read. `quick_filter` lists the five names in its `case`, and the view lists them again as literal options (for the i18n-tasks unused check). Use the constant in `quick_filter`'s guard or drop it, so the list of filters lives in one place — `app/models/month_range.rb:8` → fixed (Drop the unused QUICK_FILTERS constant)

## Round 3 — 2026-12-02T13:45Z — fc5048fe

Still no `REVIEW.md` or `REVIEW.local.md`; the default Bugs, Security, Compliance and Design passes apply.

Checks run on fc5048fe (Ruby 4.0.10 through rv), on top of `origin/main` at ae310bd2:

- `bin/rails test`: 1745 runs, 5272 assertions, 0 failures, 0 errors, 0 skips.
- `bundle exec rubocop`: 480 files, no offenses. `i18n-tasks check-normalized`: normalized.
- Brakeman: no warnings. `bundler-audit check`: no vulnerabilities.
- herb-lint: 1 error, `actionview-no-silent-helper` in `app/views/appropriations/_progress.html.erb:5`. This branch does not touch that file. The worktree's `node_modules` holds `@herb-tools/linter` 0.10.4, where `package-lock.json` pins 0.11.2. CI on ae310bd2 (same file, 0.11.2) is green. So it is a stale local install, no branch defect. The pre-push `herb-lint-full` hook runs the local copy and fails until `npm install` runs in this worktree.
- System test not run this round; the system test file did not change since round 2.

Since round 2: the branch was rebased onto ae310bd2 (`load_defaults 8.1`), and `QUICK_FILTERS` is gone. The round 2 nit holds: `quick_filter`'s `case` is the one list in Ruby.

Bugs: none found. `DateRange.from_filter` now returns a `MonthRange` for `last_month`, `three_months`, `last_year` and the default; `MenuMap`'s `Dashboard.new.budget_summary` and `budget_status` without dates count whole months, as invariant 4 asks. `year_to_date` and `month_to_date` keep days / 30. `selectable_months` reads `Transaction.unscoped`, which drops only the `booked_at` ordering default scope.

Security: unchanged from round 2. Only `filter`, `from_month` and `to_month` reach `MonthRange.from_selection`; a hash or array value fails `MONTH_FORMAT` and gives the current month.

Compliance: every Proof test exists and is green. Two departures from `plan.md` are not in its implementation notes: `DateRange.from_filter` changed (the plan says it does not), and `QUICK_FILTERS` is dropped. Both follow from round 1 and round 2 findings, so they are no defect.

Base: `origin/dashboard-month-picker` still holds 0ba78f15, the pre-rebase branch. A plain `git push` is not a fast-forward; rule 20 asks for `--force-with-lease`.

- [ ] Nit: `MonthRange.spanning` declares `#: (Date first_month, Date last_month)`, but `DateRange.from_filter` calls it four times with `ActiveSupport::TimeWithZone` (`Time.current.last_month`, `Time.current`). It works because both respond to `beginning_of_month`, but the signature is wrong for those callers. Pass `Date.current`-based dates there, or let `from_filter` delegate the whole-month filters to `MonthRange.from_selection(filter:, …)`, which also removes the second copy of the quick-filter month maths — `app/models/date_range.rb:49` → fixed (Let DateRange.from_filter hand whole-month filters to MonthRange)
- [ ] Nit: `Dashboard#months_between` repeats the `year * 12 + month` arithmetic of `MonthRange#month_count`. The month count of a span now lives in two places. `MonthRange.spanning(first_month, last_month).month_count - 1` gives the same offset from one source — `app/models/dashboard.rb:262` → fixed (Count the pickable months through MonthRange)

## Round 4 — 2026-12-10T13:56Z — afe05e19

Still no `REVIEW.md` or `REVIEW.local.md`; the default Bugs, Security, Compliance and Design passes apply.

Checks run on afe05e19 (Ruby 4.0.10 through rv), on top of `origin/main` at edb781ad (the merge base is `origin/main`):

- `bin/rails test`: 1745 runs, 5272 assertions, 0 failures, 0 errors, 0 skips.
- `bundle exec rubocop`: 480 files, no offenses. `i18n-tasks check-normalized`: normalized. `i18n-tasks unused`: every translation is in use.
- Brakeman: no warnings.
- herb-lint: the same 1 error as round 3, in `app/views/appropriations/_progress.html.erb`, from the stale local `@herb-tools/linter`. This branch does not touch that file.
- `bundler-audit check`: websocket-driver 0.9.1 has two High advisories (needs >= 0.9.2). This branch does not touch `Gemfile.lock`. CI on main (run 48559443367, `ci / scan_ruby`) is red for the same reason. Dependabot PR #452 bumps it. This branch's pull request stays red on `scan_ruby` until #452 merges and the branch is rebased.
- System test not run this round; the system test file did not change since round 2.

Since round 3: `DateRange.from_filter` hands `last_month`, `three_months`, `last_year` and the default to `MonthRange.from_selection`, and `selectable_months` counts its months through `MonthRange.spanning(...).month_count`. Both round 3 nits are fixed.

Bugs: none found. `from_filter` keeps its results: `test/models/date_range_test.rb` checks each filter's span and class. `spanning` now gets `Date` values only, so its `#:` signature holds. `selectable_months` gives the same months; the five `selectable_months` tests are green.

Security: unchanged from round 3. Only `filter`, `from_month` and `to_month` reach `MonthRange.from_selection`.

Compliance: every Proof test exists and is green. No test was skipped or deleted.

Design: the month count of a span and the quick-filter month maths each live in one place, `MonthRange`.

No findings this round.
