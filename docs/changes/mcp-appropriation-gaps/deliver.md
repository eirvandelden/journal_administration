# Delivery account: mcp-appropriation-gaps

## Behaviour delivered

- `show_appropriation(appropriation_id)`: a header with purpose, recipient, budget year, appropriated, charged and left; then one line per charge, earliest first, undated last as "no date", a refund with a minus, a part as "transaction #N, part #M". An unknown id is an error answer.
- `uncharge_from_appropriation(transaction_id, transaction_split_id?)`: clears the charge on a payment or one part and answers with the appropriation and what it has left; the payment keeps its category. Not charged is a plain answer; a part of another payment or an unknown transaction is an error answer.
- `find_transactions`: each line names "charged to X" or "parts charged to A, B".
- Parity: `appropriations#show` and both `appropriation_charges#destroy` actions now map to tools.
- `crass` 1.0.8 → 1.0.10 and `action_text-trix` 2.1.19 → 2.1.21, each in its own commit, clearing pre-existing Bundler Audit advisories that `main` still has. Nothing in `app` or `config` uses Action Text.

## Evidence

Through `POST /mcp` on a copy of the development books, inside a rolled-back transaction: `tools/list` names both tools; `show_appropriation` printed "appropriated 50.00, charged 8.00, left 42.00" with a whole charge and a part; `find_transactions` named both charges; uncharging answered "Uncharged 4.00 from Kerst Etienne 2026, which has 46.00 left.", a repeat "Transaction #15507 was not charged."; wrong part and unknown ids answered as errors; the rollback held.

## Checks

At c335b835: full suite 1776 runs, 0 failures; RuboCop no offences; Brakeman no warnings; Bundler Audit clean with a freshly updated advisory database. The first CI run of the pull request failed `scan_ruby` on the `action_text-trix` advisories (the local advisory database was stale); the bump fixes that.

## Review

Round 1 (Claude reviewer): 3 nits — the dated charge line and the kept category were not asserted, and "part order" used a glossary Avoid word. All fixed in "Assert the charge line date and kept category; say part number". Round 2: no findings. Round 3, after the `action_text-trix` bump: no findings. Codex not enabled.

## Limitations

- The live MCP stays behind `main` until a production deploy, which needs Etienne's approval.
- Multi-line bank notes print over several lines, as in `find_transactions` and `show_transaction`.
- The implement stage built the code in one commit and wrote tests alongside the code rather than strictly first.
