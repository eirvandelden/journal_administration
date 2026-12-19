# Plan: The assistant reads and clears appropriation charges

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-15). Type: feature. Delivery: autonomous. Codex: no.

## Problem

An assistant that charges payments to appropriations through the MCP cannot see what an appropriation already holds, and cannot take a wrong charge off. `list_appropriations` gives only totals: Kerst 2026 #6 Chiara and #7 Cosimo each show 2.99 charged, and nothing tells the assistant which payment that is. So it cannot avoid a double charge or check a wrong one. `find_transactions` does not say whether a payment is already charged, so the assistant needs one `show_transaction` call per payment to find out. The UI does all three: `appropriations#show` lists the charges, and both `appropriation_charges#destroy` actions clear one.

## Proposed outcome

The assistant can, through the MCP alone: list every charge on one appropriation; clear the charge on a payment or on one part of a split payment; and see in a `find_transactions` result which payments and parts are charged, and to what.

## Affected users and systems

- Etienne and the household, through an AI assistant on the `/mcp` endpoint.
- `app/tools/assistant/` (two new tools, one changed), `AssistantController#tools`, the parity test.

## Constraints

- MCP parity: each new tool mirrors a routed UI action, and its entry moves from `EXCLUDED` to `TOOL_FOR` in `test/integration/assistant_parity_test.rb`.
- No change to how `Appropriation`, `Transaction` or `TransactionSplit` count, charge or refuse: the tools read or clear what the UI already reads or clears.
- Amounts in euros with two decimals (`Assistant::Tool.euros`), as every tool answers.
- A tool that prints a charge must not query once per row it prints (`test/integration/assistant_query_counts_test.rb`).
- Approved permissions: none needed. No gems, no migrations that drop or remove, no deploy files.

## In scope

- `show_appropriation`: mirrors `appropriations#show`.
- `uncharge_from_appropriation`: mirrors `transactions/appropriation_charges#destroy` and `transaction_splits/appropriation_charges#destroy`.
- `find_transactions` names the charge of each payment and of its charged parts.
- Glossary term **Charge**.

## Out of scope

- Deploying `main` to production (the live MCP lists 22 of 42 tools). A deploy needs Etienne's explicit approval (playbook rule 13); it is a follow-up after this change merges.
- Charging the Christmas gifts themselves.
- Any change to how appropriations count, charge or refuse.
- `appropriations#destroy` parity; it stays `LATER_SLICE`.
- `show_transaction`, which already names charges.

## Acceptance criteria

Appropriation #6 and its 2.99 charge come from the real books. The other numbers are examples; the tests build the same shapes from fixtures.

- **Show, with charges:** Kerst 2026 #6 for Chiara, 50.00 appropriated, holds one 2.99 Action payment (#812) and one 4.00 part (#33) of an H&M payment (#815). `show_appropriation(6)` answers a header "6: Kerst for Chiara, budget year 2026, appropriated 50.00, charged 6.99, left 43.01", then one line per charge, earliest first, each with date, amount, "from <account> to <account>", note, "transaction #812", and "transaction #815, part #33" for the part.
- **Show, refund:** a 1.50 returned item (a debit) charged to #6 prints as -1.50, so the lines add up to the header's charged amount.
- **Show, undated:** a charge without a booking date prints "no date" and comes last, as on the appropriation page.
- **Show, empty:** an appropriation with no charges answers its header and "Nothing is charged to it yet."
- **Show, unknown:** `show_appropriation(9999)` answers a problem "No appropriation #9999 exists."
- **Uncharge a payment:** payment #812 is charged to #6. `uncharge_from_appropriation(812)` clears it and answers "Uncharged 2.99 from Kerst Chiara 2026, which has 46.00 left." (the 4.00 part #33 stays charged) The payment keeps its category. Uncharging a refund prints its amount with a minus, as `show_appropriation` does.
- **Uncharge a part:** part #33 of payment #815 is charged to #6. `uncharge_from_appropriation(815, 33)` clears only that part; the other parts keep their charges.
- **Uncharge, not charged:** a payment with no charge answers plainly "Transaction #812 was not charged.", no change, no error. A part with no charge answers "Part #33 of transaction #815 was not charged." A split payment named without a part number, and a transfer, get the payment's plain answer.
- **Uncharge, wrong part:** `uncharge_from_appropriation(812, 99)` where #99 is not a part of #812 answers a problem "Transaction #812 has no part #99.", no change.
- **Uncharge, unknown:** an unknown transaction number answers a problem "No transaction #… exists."
- **Find, whole charge:** a `find_transactions` line for a payment charged as a whole ends with "charged to Kerst Chiara 2026".
- **Find, charged parts:** a line for a split payment with charged parts ends with "parts charged to Kerst Chiara 2026, Kerst Cosimo 2026", each appropriation named once.
- **Find, not charged:** a line for an uncharged payment reads as it does today.
- **Parity:** the parity test passes with `appropriations#show` mapped to `show_appropriation` and both `appropriation_charges#destroy` actions mapped to `uncharge_from_appropriation`.

## Decisions

- Keep `show_appropriation`, `uncharge_from_appropriation` and the `find_transactions` charge line together in one plan — each is small, and they share the parity map and the tool registry.
- Deliver autonomously, without Codex — no reason given.
- Print a refund (a charged debit) with a minus in `show_appropriation` — the lines then add up to the header's charged amount.
- A split payment named without a part number answers as an uncharged payment — simpler; the assistant uses `show_transaction` to find the parts.
- A payment or part with no charge gets a plain answer, not a problem — matches `unlink_receipt_payment`; a repeat call is harmless.
- `find_transactions` names each charged part's appropriation — the assistant sees every charge without `show_transaction`.
- Add **Charge** to the glossary — the tools, the plan and the glossary share one word.
- Build design B, behaviour on the owning models (agreed) — the sign rule sits beside `Appropriation#charged_on`, `part_of` exists once, and the tools stay thin.
- Bump `crass` (1.0.10) and `action_text-trix` (2.1.21) on this branch, each in its own commit, to clear pre-existing Bundler Audit advisories that `main` still has — Etienne, 2026-12-19: rebase first, then bump here if `main` still lacks the fix.

## Open questions

None.

## Design

### Domain terms

- **Appropriation** (glossary): a sum set aside for one purpose and one person in one budget year.
- **Charge** (new, agreed): a payment, or one part of a split payment, counted against an appropriation; a charged debit is a refund. In code: the `Chargeable` concern on `Transaction` and `TransactionSplit`.
- **Charge amount**: what one charge counts against its appropriation, in cents. A credit counts its amount, a debit (refund) minus its amount, a transfer 0. Same rule as `Appropriation#charged_on` and `WITH_MONEY_LEFT_SQL`.
- **Uncharge**: clear a charge. The payment or part, and its category, stay.
- **Payment** / **part**: the words the tools already use for `Transaction` and `TransactionSplit`; `whole_payment` gives the payment a charge belongs to.

No word in this plan is on a glossary `Avoid:` list.

### Diagrams

Before (from `db/schema.rb`; no schema change in this plan):

```mermaid
erDiagram
  people ||--o{ appropriations : "receives"
  appropriations ||--o{ transactions : "charged with"
  appropriations ||--o{ transaction_splits : "charged with"
  transactions ||--o{ transaction_splits : "split into"
```

After, the touched objects:

```mermaid
classDiagram
  class Chargeable {
    <<concern>>
    +charge_amount() Integer
    +whole_payment() Transaction
  }
  class Transaction {
    +appropriations_of_parts() Array
  }
  class TransactionSplit
  class Appropriation {
    +charges() Array
    +charged() Integer
    +balance() Integer
  }
  class Tool {
    -part_of(transaction, id)$
  }
  class ShowAppropriation { +call()$ }
  class UnchargeFromAppropriation { +call()$ }
  class FindTransactions { +call()$ }
  class ChargeToAppropriation { +call()$ }
  Transaction ..|> Chargeable : includes
  TransactionSplit ..|> Chargeable : includes
  Transaction "1" --> "*" TransactionSplit : split into
  Appropriation "1" --> "*" Chargeable : charged with
  Tool <|-- ShowAppropriation : is a
  Tool <|-- UnchargeFromAppropriation : is a
  Tool <|-- FindTransactions : is a
  Tool <|-- ChargeToAppropriation : is a
  ShowAppropriation ..> Appropriation : asks charges
  UnchargeFromAppropriation ..> Chargeable : clears appropriation
  FindTransactions ..> Transaction : asks appropriations_of_parts
```

Uncharging:

```mermaid
sequenceDiagram
  participant A as Assistant
  participant U as UnchargeFromAppropriation
  participant T as Transaction
  participant C as Chargeable
  participant P as Appropriation
  A ->> U : call(transaction_id, transaction_split_id?)
  U ->> T : find_by(id)
  U ->> T : transaction_splits.find_by(id), through Tool.part_of
  U ->> C : appropriation
  alt not charged
    U -->> A : plain answer "was not charged"
  else charged
    U ->> C : appropriation, kept before the update
    U ->> C : update(appropriation: nil)
    U ->> P : balance
    U -->> A : "Uncharged X from A, which has Y left."
  end
```

CRC cards:

| Class | Responsibility | Collaborators |
|---|---|---|
| `Chargeable` | Says what one charge counts against its appropriation. | `whole_payment` |
| `Transaction` | Names the appropriations its loaded parts are charged to. | `TransactionSplit` |
| `Appropriation` | Gives its charges in reading order, with their accounts loaded. | `Transaction`, `TransactionSplit` |
| `Assistant::ShowAppropriation` | Writes one appropriation and its charges as text. | `Appropriation`, `Chargeable` |
| `Assistant::UnchargeFromAppropriation` | Turns an uncharge request into `update(appropriation: nil)`. | `Transaction`, `Chargeable`, `Appropriation` |
| `Assistant::FindTransactions` | Writes matching transactions as text. | `Transaction` |

### Signatures

`app/models/concerns/chargeable.rb` — lets a payment, or one part of it, count against an appropriation.

```ruby
CHARGE_SIGNS = { "Credit" => 1, "Debit" => -1 }.freeze

# What it counts against its appropriation in cents: a credit adds, a debit (a refund) subtracts, a transfer nothing
#: () -> Integer
def charge_amount = amount * CHARGE_SIGNS.fetch(whole_payment.type, 0)
```

`app/models/transaction.rb` — a financial transaction between accounts.

```ruby
# The appropriations its parts are charged to, each once, by part number; reads the parts already loaded
#: () -> Array[Appropriation]
def appropriations_of_parts = transaction_splits.sort_by(&:id).filter_map(&:appropriation).uniq
```

`app/models/appropriation.rb` — signature unchanged; the body adds preloads, the records and order stay.

```ruby
# The payments and split parts charged to it, earliest payment first and undated ones last, with their accounts loaded
#: () -> Array[Transaction | TransactionSplit]
def charges
  dated, undated = (transactions.unscope(:order).includes(:debitor, :creditor).to_a +
    transaction_splits.includes(financial_transaction: %i[debitor creditor]).to_a).partition(&:booked_at)

  dated.sort_by(&:booked_at) + undated
end
```

`app/tools/assistant/tool.rb` — `part_of` moves here from `charge_to_appropriation.rb`, private, same body and message. `ChargeToAppropriation` uses the inherited method and behaves as before.

```ruby
# The named part, only among the payment's own parts
#: (Transaction transaction, Integer transaction_split_id) -> (MCP::Tool::Response | TransactionSplit)
def self.part_of(transaction, transaction_split_id)
```

`app/tools/assistant/show_appropriation.rb` (new) — shows an assistant one appropriation and every charge on it. `annotations read_only_hint: true`.

```ruby
# Mirrors appropriations#show
#: (appropriation_id: Integer, server_context: untyped) -> MCP::Tool::Response
def self.call(appropriation_id:, server_context:)
```

- Loads `Appropriation.includes(:person).find_by(id:)`; unknown id → `problem("No appropriation #<id> exists.")`.
- Header: `"<id>: <purpose> for <recipient_name>, budget year <year>, appropriated X, charged Y, left Z"`.
- No charges → header plus `"Nothing is charged to it yet."`.
- Otherwise one line per entry of `charges`, same order: `"<date | no date>: <euros(charge_amount)> from <whole_payment.debitor&.name> to <whole_payment.creditor&.name> - <note> (transaction #<whole_payment.id>[, part #<id>])"`. The part suffix appears for a `TransactionSplit`. Accounts are written with `&.name`, as `FindTransactions.describe` and `ShowTransaction.summary` do, never with `Account#to_s`: that falls back to `numbers` and reads `account_numbers` once per row.
- Private helpers: `header`, `line`.

`app/tools/assistant/uncharge_from_appropriation.rb` (new) — lets an assistant clear the charge on a payment or one part of it. `annotations idempotent_hint: true`.

```ruby
# Mirrors transactions/appropriation_charges#destroy and transaction_splits/appropriation_charges#destroy
#: (transaction_id: Integer, server_context: untyped, ?transaction_split_id: Integer?) -> MCP::Tool::Response
def self.call(transaction_id:, server_context:, transaction_split_id: nil)
```

1. Unknown transaction → `problem("No transaction #<id> exists.")`.
2. A part named → `part_of`; a part not among the payment's parts → its problem, no change.
3. `chargeable.appropriation` nil → plain answer "Transaction #N was not charged." or "Part #M of transaction #N was not charged.", no change. Covers a transfer, a split payment named whole, and the remainder part (`part_of` looks among all parts, so a remainder id resolves; a remainder is never charged).
4. Keep `appropriation = chargeable.appropriation` in a local before the update, because the association reads nil after it.
5. `update(appropriation: nil)` refused → `refusal(chargeable)`, no change.
6. Otherwise → `"Uncharged <euros(charge_amount)> from <appropriation>, which has <euros(appropriation.balance)> left."`. Nothing calls `charged` on that appropriation object before the update, so its `balance` is computed fresh after it; no `reload` (it would not clear the `@charged` memo anyway).
- Private helpers: `chargeable_in`, `not_charged`, `uncharge`.

`app/tools/assistant/find_transactions.rb` — `call` keeps its signature. Private changes only:

- `narrowed` adds `appropriation: :person` and `transaction_splits: { appropriation: :person }` to `includes`.
- New private `charge_of(transaction)`: `" charged to <appropriation>"` for a whole charge, `" parts charged to A, B"` from `appropriations_of_parts`, else nil.
- `describe` puts `charge_of` after the category and before `" - note"`, where `ShowTransaction.summary` puts it.
- The description gains: "Each line names any charge to an appropriation."

`app/controllers/assistant_controller.rb` — `#tools` registers `Assistant::ShowAppropriation` and `Assistant::UnchargeFromAppropriation`, alphabetically.

Not checked: the project has no Steepfile; the inline RBS comments document the types.

### Complexity

- `show_appropriation`: at most 13 queries, whatever the number of charges: 2 for the appropriation and person, 4 sums for `charged` (`balance` reuses the memo), at most 7 for `charges` (payments, their debitors and creditors, parts, the parts' payments, and those payments' debitors and creditors).
- `uncharge_from_appropriation`: constant: find the payment, the part, the appropriation and its person; the existing save validations; 4 sums for `balance`. Not charged: 1–2 queries, no write.
- `find_transactions`: at most 5 more queries, whatever the limit: parts, appropriations of whole charges and of parts, their people. Rails skips a preload when every key is nil.
- `appropriations#show` (UI): at most 4 more constant queries for the accounts it does not print. Its test "the show page runs as many queries for three charged split parts as for one" stays green.

### Invariants

1. The charge lines of `show_appropriation` add up to `Appropriation#charged`. Enforced by `Chargeable#charge_amount`, which uses the sign rule of `charged_on`. → `test/models/appropriation_test.rb` "the charge amounts of its charges add up to what is charged".
2. Uncharging changes only the `appropriation_id` of the one record named. Enforced by the tool calling `update(appropriation: nil)` on the resolved chargeable only. → tool test "uncharging a part leaves the other parts charged".
3. Uncharging something not charged writes nothing. Enforced by the `appropriation.nil?` guard before the update. → tool tests for a transfer and for a split payment named whole: answer not an error, `updated_at` unchanged.
4. A part resolves only among its own payment's parts. Enforced by `Tool.part_of` (`transaction.transaction_splits.find_by`). → tool test with another payment's part id.
5. A `find_transactions` line names at most one of "charged to" and "parts charged to". Enforced by the existing validations `split_must_be_charged_per_part` and `financial_transaction_must_not_be_charged_as_a_whole`; no new test.
6. The uncharge answer shows the balance after the change. Enforced by reading `balance` only after the update, on an appropriation object whose `@charged` memo was never filled before it. → tool test comparing the answered balance with `Appropriation.find(id).balance`.
7. `show_appropriation` and `find_transactions` run a constant number of queries. Enforced by the preloads in `Appropriation#charges` and `FindTransactions.narrowed`. → query-count tests whose baseline already holds one whole charge and one charged part.

### Alternatives

- **A, least change** (rejected): two tools, no model touched, an ActiveRecord `Preloader` and the sign rule inside the tool, `part_of` copied. Rejected: the sign rule must change together with `charged_on` across classes, `part_of` exists twice, and a persistence detail lives in a tool. Its answer for a split payment named whole also listed the parts, against the decision above.
- **B, behaviour on the owning models** (chosen): as above.
- **C, cheapest queries** (rejected): one `eager_load` for show, SQL subqueries with `GROUP_CONCAT` naming charges in `find_transactions`, `update_columns` to uncharge. Rejected: `to_s` is written a second time as SQL, `update_columns` skips the validations the UI's destroy runs (against the constraint that refusals do not change), `GROUP_CONCAT … ORDER BY` ties it to SQLite 3.44+, and show returns T × S rows, all to save a few constant queries.

## Design decisions

- The uncharge answer prints the charge amount, signed as in `show_appropriation`, so a refund reads "Uncharged -1.50 from …". Settled at the design gate; Etienne raised no objection.
- `Appropriation#charges` preloads the accounts for every caller, not behind a keyword: the UI page pays at most 4 constant queries, and one method keeps one meaning.
- No `Chargeable#uncharge` wrapper: it would only forward `update(appropriation: nil)` and pull the UI controllers into an MCP change.
- The query-count tests start from a charged baseline (one whole charge and one charged part), because Rails skips a preload when no row has a charge and a bare baseline would hide an N+1.
- No conflict with `## Decisions`.

## Integration points

- The MCP endpoint `/mcp` (`AssistantController`) and every client that lists its tools.
- `appropriations#show` reads `Appropriation#charges`; its preloads change, its output does not.
- `ChargeToAppropriation` now inherits `part_of`.
- Deliberate divergence: the UI's `TransactionSplits::AppropriationChargesController` looks a part up among `explicit_transaction_splits` (a remainder id gives 404). `Tool.part_of` looks among all `transaction_splits`, as `charge_to_appropriation` does today, so a remainder id resolves and gets the plain "was not charged" answer. Harmless: `remainder_must_not_be_charged` keeps a remainder from ever carrying a charge.

## Files that change

- `app/models/concerns/chargeable.rb` — `charge_amount`, the sign rule on the charge.
- `app/models/transaction.rb` — `appropriations_of_parts`.
- `app/models/appropriation.rb` — `charges` preloads accounts.
- `app/tools/assistant/tool.rb` — receives `part_of`.
- `app/tools/assistant/charge_to_appropriation.rb` — drops its own `part_of`.
- `app/tools/assistant/show_appropriation.rb` (new) — tool `show_appropriation`.
- `app/tools/assistant/uncharge_from_appropriation.rb` (new) — tool `uncharge_from_appropriation`.
- `app/tools/assistant/find_transactions.rb` — charge on each line.
- `app/controllers/assistant_controller.rb` — registers the two tools.
- `test/integration/assistant_parity_test.rb` — parity map: `"appropriations#show" => "show_appropriation"`, `"transactions/appropriation_charges#destroy" => "uncharge_from_appropriation"`, `"transaction_splits/appropriation_charges#destroy" => "uncharge_from_appropriation"` move from `EXCLUDED` to `TOOL_FOR`; `appropriations#destroy` stays `LATER_SLICE`.
- `test/integration/assistant_appropriations_test.rb` (new) — the acceptance tests through `/mcp`.
- `test/integration/assistant_query_counts_test.rb` — two query-count tests.
- `test/tools/assistant/show_appropriation_test.rb` (new), `test/tools/assistant/uncharge_from_appropriation_test.rb` (new), `test/tools/assistant/find_transactions_test.rb` — unit tests.
- `test/models/appropriation_test.rb`, `test/models/transaction_test.rb`, `test/models/transaction_split_test.rb` — model unit tests.
- `GLOSSARY.md` — the term **Charge**, in its own commit on acceptance.

## Order of work

1. Write the acceptance test "the assistant shows an appropriation with its charges" in `test/integration/assistant_appropriations_test.rb`, run it, watch it fail (unknown tool).
2. `Chargeable#charge_amount` with its model tests (red, green, commit).
3. `Appropriation#charges` preloads, with the sum invariant test; run `test/integration/appropriations_test.rb` to keep the UI page green.
4. `Assistant::ShowAppropriation` and its unit tests; register it; move `appropriations#show` in the parity map. Step 1 turns green.
5. Query-count test for `show_appropriation`.
6. Move `part_of` to `Assistant::Tool`; run `charge_to_appropriation_test.rb` green.
7. Acceptance test for uncharging a payment and a part, watch it fail; then `Assistant::UnchargeFromAppropriation` with its unit tests; register it; move both `appropriation_charges#destroy` entries.
8. Acceptance test for `find_transactions` charge lines, watch it fail; `Transaction#appropriations_of_parts` with its model test; the `find_transactions` change with its unit tests and query-count test.
9. Full suite, `bundle exec rubocop`, `bundle exec brakeman --no-pager -q`, `bundle exec bundler-audit check`, through `delivery-evidence`.

## Risks

- The preload in `Appropriation#charges` adds constant queries to the UI page. Guarded by the existing UI query-count test.
- The sign rule now lives in three places: two SQL `CASE` expressions in `Appropriation` and `Chargeable::CHARGE_SIGNS`. Only the sum invariant test guards them together.
- The existing `find_transactions` query-count test compares two filtered result sets. A later fixture that charges a payment in only one set would turn it red without a real N+1.
- Moving `part_of` changes `ChargeToAppropriation`'s file; its existing tests guard its behaviour.
- The live MCP stays behind `main` until the out-of-scope deploy; the assistant sees none of this before then.

## Proof

- Show, with charges → `test/integration/assistant_appropriations_test.rb` "the assistant shows an appropriation with its charges"
- Show, refund → `test/tools/assistant/show_appropriation_test.rb` "prints a refund with a minus, so the lines add up to what is charged"
- Show, undated → `test/tools/assistant/show_appropriation_test.rb` "prints an undated charge last as no date"
- Show, empty → `test/tools/assistant/show_appropriation_test.rb` "says nothing is charged yet"
- Show, unknown → `test/tools/assistant/show_appropriation_test.rb` "refuses an unknown appropriation"
- Uncharge a payment → `test/integration/assistant_appropriations_test.rb` "the assistant uncharges a payment and is told what is left"
- Uncharge a part → `test/integration/assistant_appropriations_test.rb` "the assistant uncharges one part of a split payment"
- Uncharge, not charged → `test/tools/assistant/uncharge_from_appropriation_test.rb` "answers plainly when the payment is not charged", "answers plainly for a split payment named whole", "answers plainly for a transfer", "answers plainly when the part is not charged"
- Uncharge, wrong part → `test/tools/assistant/uncharge_from_appropriation_test.rb` "refuses a part of another payment"
- Uncharge, unknown → `test/tools/assistant/uncharge_from_appropriation_test.rb` "refuses an unknown transaction"
- Find, whole charge → `test/integration/assistant_appropriations_test.rb` "finding transactions names the appropriation a payment is charged to"
- Find, charged parts → `test/tools/assistant/find_transactions_test.rb` "names each appropriation its parts are charged to once"
- Find, not charged → `test/tools/assistant/find_transactions_test.rb` "prints an uncharged payment as before"
- Parity → `test/integration/assistant_parity_test.rb` "every routed UI action has a tool or a stated exclusion", "every mapped tool is one the assistant lists"
- Query count: `show_appropriation` runs as many queries for many charges as for one → `test/integration/assistant_query_counts_test.rb` "showing an appropriation runs as many queries for many charges as for one"
- Query count: `find_transactions` runs as many queries for many charged rows as for one → `test/integration/assistant_query_counts_test.rb` "finding transactions runs as many queries for many charged rows as for one"
- Query count: the UI appropriation page stays flat → `test/integration/appropriations_test.rb` "the show page runs as many queries for three charged split parts as for one" (existing)
- Invariant: the charge lines add up to charged, enforced by `Chargeable#charge_amount` → `test/models/appropriation_test.rb` "the charge amounts of its charges add up to what is charged"
- Invariant: uncharging changes only the named record, enforced by the tool → `test/tools/assistant/uncharge_from_appropriation_test.rb` "uncharging a part leaves the other parts charged"
- Invariant: not charged writes nothing, enforced by the nil guard → `test/tools/assistant/uncharge_from_appropriation_test.rb` "answers plainly for a transfer" (asserts `updated_at` unchanged)
- Invariant: a part resolves only among its payment's parts, enforced by `Tool.part_of` → `test/tools/assistant/uncharge_from_appropriation_test.rb` "refuses a part of another payment"
- Uncharge, refused by the books → `test/tools/assistant/uncharge_from_appropriation_test.rb` "passes on the books' refusal" (a charged credit turned invalid with `update_columns`; the answer is an error and `appropriation_id` stays)
- Uncharge, remainder part → `test/tools/assistant/uncharge_from_appropriation_test.rb` "answers plainly for the remainder part"
- Invariant: the answered balance is the balance after the change, enforced by reading `balance` after the update → `test/tools/assistant/uncharge_from_appropriation_test.rb` "answers the balance left after uncharging"

Per changed file, the unit tests expected:

- `app/models/concerns/chargeable.rb`: `Transaction#charge_amount` "counts a credit's amount", "counts a debit's amount negated", "counts a transfer as nothing" (in `test/models/transaction_test.rb`); `TransactionSplit#charge_amount` "takes its sign from its payment" (in `test/models/transaction_split_test.rb`).
- `app/models/transaction.rb`: `Transaction#appropriations_of_parts` "names each appropriation once, by part number", "is empty when no part is charged".
- `app/models/appropriation.rb`: `Appropriation#charges` "#charges lists whole payments and split parts by payment date" and "#charges lists a payment without a booking date last" (existing, stay green), "the charge amounts of its charges add up to what is charged".
- `app/tools/assistant/tool.rb`, `charge_to_appropriation.rb`: existing `charge_to_appropriation_test.rb` stays green.
- `app/tools/assistant/show_appropriation.rb`: the five tests named above.
- `app/tools/assistant/uncharge_from_appropriation.rb`: the tests named above, plus "uncharges a refund and prints its amount with a minus".
- `app/tools/assistant/find_transactions.rb`: the two tests named above, plus "names the appropriation of a payment charged whole".

Test setup: fixtures `appropriations(:sinterklaas_chiara)` and `appropriations(:christmas_etienne)`, and the transfer fixtures in `transactions.yml`. Charged payments come from `AppropriationPayments#credit` (`test/test_helpers/appropriation_payments.rb`); parts from `credit(...).transaction_splits.create!(...)`, as `appropriation_test.rb`'s `credit_part` does; `debit(...)` only for the refund cases. Never `charge_split_part` or `webshop_sinterklaas`: those are debits, so their parts print as refunds. No faked boundaries; tool unit tests call `Assistant::<Tool>.call(..., server_context: nil)`, integration tests go through `/mcp` with `AssistantRequests`.

---
Domain skills applied: software-design, glossary, diagrams, rails-architecture (behaviour on the owning model), rails-testing (Minitest, fixtures, query-count tests).

## Critique

### Round 1 (fresh Claude, opus)

- Invariant 6 claimed `reload` clears the `@charged` memo; it does not, and the tool must keep the appropriation in a local before the update clears the association → fixed (step 4 keeps the appropriation in a local, `reload` and its claim removed, invariant 6 and the sequence diagram reworded)
- The uncharge criterion said 47.01 left while the show criterion also charges the 4.00 part, so the right balance is 46.00 → fixed (criterion now says 46.00, with the part still charged)
- The test setup pointed at `charge_split_part`, whose payment is a debit, so its parts would print as refunds → fixed (test setup now uses `AppropriationPayments#credit` and `credit_part`, `debit` only for refunds)
- The refusal branch of the uncharge tool had no test → fixed (Proof adds "passes on the books' refusal")
- "Transaction #N was not charged." is untrue for a split payment whose parts are charged → dismissed: Etienne chose on 2026-12-15 to keep the recorded decision and its text
- `Tool.part_of` resolves a remainder id while the UI returns 404, and no test proves the remainder answer → fixed (Proof adds "answers plainly for the remainder part"; Integration points records the divergence and why it is harmless)
- The line format did not say how accounts are written, and `Account#to_s` would query `account_numbers` once per row → fixed (signature now specifies `whole_payment.debitor&.name` and `creditor&.name`, and names the `to_s` trap)
- The show header duplicates the private `ListAppropriations.describe` line → dismissed: the show header adds the budget year for one appropriation, and sharing a helper would touch `list_appropriations` for one line of wording
- The two scope bullets under Decisions repeated one reason that does not fit the `find_transactions` line → fixed (merged into one bullet carrying Etienne's reason)
