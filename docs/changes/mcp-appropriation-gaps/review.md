## Round 1 — 2026-12-19 20:18 UTC — 962fb01d

- [ ] Nit: The "Show, with charges" criterion asks for a date on each charge line, but no test asserts the date of a dated charge: the integration test matches only the text after the date, and the undated unit test checks only the line's position for "Dated". Assert one full line, e.g. "2026-10-20: 2.99 from Unknown Account to Spaarrekening - Action (transaction #…)". — `test/integration/assistant_appropriations_test.rb:26` → fixed (Assert the charge line date and kept category; say part number)
- [ ] Nit: The "Uncharge a payment" criterion says "The payment keeps its category", but no test asserts it. Add `assert_equal categories(:gifts), @payment.reload.category` to the uncharge integration test. — `test/integration/assistant_appropriations_test.rb:31` → fixed (Assert the charge line date and kept category; say part number)
- [ ] Nit: "order" is on the glossary's Avoid list (under Delivery), and the comment and the test name for `appropriations_of_parts` say "in part order". Here it means sequence, not a delivery, but the plan claimed no Avoid word is used. Reword to "by part number" or "in the order the parts were made". — `app/models/transaction.rb:85`, `test/models/transaction_test.rb:20` → fixed (Assert the charge line date and kept category; say part number)

No root `REVIEW.md` or `REVIEW.local.md` exists, so this round used the default Bugs, Security, Compliance and Design passes. Reviewed `git diff origin/main...HEAD` after `git fetch origin`; the working tree was clean.

### Validation

- Full Rails suite: 1776 runs, 5346 assertions, 0 failures, 0 errors, 0 skips.
- RuboCop: 485 files, no offenses.
- Brakeman: no warnings.
- Bundler Audit: no vulnerabilities.
- `i18n-tasks normalize`: no change.
- Herb: not run; the diff touches no ERB.

### Bugs

None found. Checked: the uncharge tool mirrors both UI `destroy` actions (`update(appropriation: nil)`, errors passed on); the appropriation is kept in a local before the update, and `balance` is read only after it, on an object whose `@charged` memo was empty; "passes on the books' refusal" fails for a real reason (`check_transfer_type_through_account_owners` refuses a Transfer between a household and an external account). The new `find_transactions` includes stay a preload: no scope in `narrowed` adds `references`, so `count` and `limit` keep their plain SQL.

### Security

None found. All inputs are integers; no raw SQL is added; the tools sit behind the existing assistant token and host check. The `crass` 1.0.8 → 1.0.10 bump is its own commit and `bundler-audit` is clean.

### Compliance

| Acceptance criterion | Proving test |
| --- | --- |
| Show, with charges | `test/integration/assistant_appropriations_test.rb` "the assistant shows an appropriation with its charges" (date not asserted, see Nit 1) |
| Show, refund | `test/tools/assistant/show_appropriation_test.rb` "prints a refund with a minus, so the lines add up to what is charged" |
| Show, undated | `test/tools/assistant/show_appropriation_test.rb` "prints an undated charge last as no date" |
| Show, empty | `test/tools/assistant/show_appropriation_test.rb` "says nothing is charged yet" |
| Show, unknown | `test/tools/assistant/show_appropriation_test.rb` "refuses an unknown appropriation" |
| Uncharge a payment | `test/integration/assistant_appropriations_test.rb` "the assistant uncharges a payment and is told what is left" (category not asserted, see Nit 2); refund sign: `uncharge_from_appropriation_test.rb` "uncharges a refund and prints its amount with a minus" |
| Uncharge a part | `test/integration/assistant_appropriations_test.rb` "the assistant uncharges one part of a split payment" |
| Uncharge, not charged | `test/tools/assistant/uncharge_from_appropriation_test.rb` "answers plainly when the payment is not charged", "… for a split payment named whole", "… for a transfer", "… when the part is not charged" |
| Uncharge, wrong part | `test/tools/assistant/uncharge_from_appropriation_test.rb` "refuses a part of another payment" |
| Uncharge, unknown | `test/tools/assistant/uncharge_from_appropriation_test.rb` "refuses an unknown transaction" |
| Find, whole charge | `test/integration/assistant_appropriations_test.rb` "finding transactions names the appropriation a payment is charged to" |
| Find, charged parts | `test/tools/assistant/find_transactions_test.rb` "names each appropriation its parts are charged to once" |
| Find, not charged | `test/tools/assistant/find_transactions_test.rb` "prints an uncharged payment as before" |
| Parity | `test/integration/assistant_parity_test.rb` (existing tests, map updated) |

Every test named in `## Proof` exists, including both query-count tests, the four invariant tests, "passes on the books' refusal" and "answers plainly for the remainder part". The existing UI query-count test is green. No existing test was weakened, skipped or deleted: the parity diff only moves three entries from `EXCLUDED` to `TOOL_FOR`.

### Design

Every new public method (`Chargeable#charge_amount`, `Transaction#appropriations_of_parts`, both `call`s) matches `### Signatures` and has an inline RBS signature. No new N+1: `Appropriation#charges` and `FindTransactions.narrowed` preload what the lines print, and both query-count tests start from a charged baseline. No new Law of Demeter chain beyond the `&.name` account pattern the plan specified. Glossary: see Nit 3.

## Round 2 — 2026-12-19 20:25 UTC — 5dbcb0e4

No findings. No root `REVIEW.md` or `REVIEW.local.md` exists, so this round used the default Bugs, Security, Compliance and Design passes. Reviewed `git diff origin/main...HEAD` after `git fetch origin`; the branch contains `origin/main` and the working tree held only this file.

### Round 1 fixes checked

- Nit 1: the integration test now asserts the full dated line "2026-10-20: 2.99 from Unknown Account to Spaarrekening - Action (transaction #…)"; the date comes from the fixed `AppropriationPayments#credit` default, so it does not drift with the clock.
- Nit 2: the uncharge integration test asserts `categories(:gifts)` on the reloaded payment.
- Nit 3: the comment on `Transaction#appropriations_of_parts` and its test name say "by part number". No added line in `app/`, `test/` or `GLOSSARY.md` uses a glossary Avoid word; the one "order" left is the Rails call `unscope(:order)`, which was already there.

### Validation

- Full Rails suite: 1776 runs, 5347 assertions, 0 failures, 0 errors, 0 skips.
- RuboCop: 485 files, no offenses.
- Brakeman: no warnings.
- Bundler Audit: no vulnerabilities.
- `i18n-tasks normalize`: no change.
- Herb: not run; the diff touches no ERB.

### Bugs

None found. The fix commit changes only tests, one comment and the plan; the production code is the same as in round 1.

### Security

None found. No change since round 1 beyond tests and a comment.

### Compliance

Every acceptance criterion in `plan.md` has a proving test, as tabled in round 1; the two gaps that round named (the charge line date, the kept category) now have assertions. No test was weakened, skipped or deleted.

### Design

None found. No change since round 1 beyond the comment wording.

## Round 3 — 2026-12-19 20:33 UTC — c335b835

No findings. No root `REVIEW.md` or `REVIEW.local.md` exists, so this round used the default Bugs, Security, Compliance and Design passes. Reviewed `git diff origin/main...HEAD` after `git fetch origin`; the branch contains `origin/main` (dc7503ab) and the working tree was clean.

### Since round 2

- `28b39077`, `f80f1d60`: the round 1–2 review and the delivery account, docs only.
- `c335b835` "Bump action_text-trix to 2.1.21": `Gemfile.lock` only (2.1.19 → 2.1.21, checksum updated), plus one `## Decisions` line in `plan.md` that records Etienne's approval of both audit bumps. `origin/main` still has 2.1.19, so the bump belongs here, as the decision says. Trix is not pinned or imported by the app; it comes in through Action Text only.
- The production code and tests are the same as in round 2.

### Branch state

The local branch and `origin/mcp-appropriation-gaps` have diverged. The remote tip is `c2cb33a8` "Remove change artifacts for mcp-appropriation-gaps" (from the first `deliver`, PR #458 open); the local branch forks at `f80f1d60`, before that commit, and adds `c335b835`. A plain `git push` is refused as non-fast-forward. This is not a finding against the change: the removal commit only deletes `docs/changes/mcp-appropriation-gaps/`, which `deliver` removes again. Pushing needs `--force-with-lease` (playbook rule 20), which the coordinator decides on.

### Validation

- Full Rails suite: 1776 runs, 5347 assertions, 0 failures, 0 errors, 0 skips.
- RuboCop: 485 files, no offenses.
- Brakeman: no warnings.
- Bundler Audit (advisory DB updated 2026-12-19): no vulnerabilities.
- `i18n-tasks normalize`: no change.
- Herb: not run; the diff touches no ERB.

### Bugs

None found. A patch-level lockfile bump of a transitive asset gem; the suite stays green.

### Security

None found. The bump clears the two `action_text-trix` XSS advisories; `bundler-audit` is clean.

### Compliance

Every acceptance criterion in `plan.md` keeps its proving test, as tabled in round 1. No test was weakened, skipped or deleted.

### Design

None found. No code change since round 2. `deliver.md` still reports checks at `5dbcb0e4` and names only the `crass` bump; `deliver` writes the account again on the next delivery.
