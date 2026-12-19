require "test_helper"
require_relative "../test_helpers/appropriation_payments"

class TransactionTest < ActiveSupport::TestCase
  class Charging < ActiveSupport::TestCase
    include AppropriationPayments

    test "#charge_amount counts a credit's amount" do
      assert_equal 500, credit(500, note: "In").charge_amount
    end

    test "#charge_amount counts a debit's amount negated" do
      assert_equal(-500, debit(500, note: "Back").charge_amount)
    end

    test "#charge_amount counts a transfer as nothing" do
      assert_equal 0, transactions(:transfer_savings).charge_amount
    end

    test "#appropriations_of_parts names each appropriation once, by part number" do
      payment = credit(1_000, note: "Parts")
      [ :sinterklaas_cosimo, :sinterklaas_chiara, :sinterklaas_cosimo ].each do |name|
        payment.transaction_splits.create!(amount: 100, category: categories(:gifts),
          appropriation: appropriations(name))
      end

      assert_equal [ appropriations(:sinterklaas_cosimo), appropriations(:sinterklaas_chiara) ],
        payment.reload.appropriations_of_parts
    end

    test "#appropriations_of_parts is empty when no part is charged" do
      payment = credit(1_000, note: "Parts")
      payment.transaction_splits.create!(amount: 100, category: categories(:gifts))

      assert_empty payment.reload.appropriations_of_parts
    end
  end

  test "managed household owners determine transaction type after a rename" do
    person = people(:etienne)
    person.update!(name: "E. van Delden")
    first_account = Account.create!(name: "Renamed owner's first account", person:)
    second_account = Account.create!(name: "Renamed owner's second account", person:)

    assert_nil first_account.owner
    assert_nil second_account.owner

    assert_instance_of Debit, transactions(:debit_grocery).reload
    assert_instance_of Credit, transactions(:credit_salary).reload
    assert_instance_of Transfer, transactions(:transfer_savings).reload
    assert_equal 5000, transactions(:debit_grocery).amount

    debit = Transaction.new(debitor: first_account, creditor: accounts(:unknown), amount: 1000)
    credit = Transaction.new(debitor: accounts(:unknown), creditor: first_account, amount: 1000)
    transfer = Transaction.new(debitor: first_account, creditor: second_account, amount: 1000)
    [ debit, credit, transfer ].each(&:valid?)

    assert_equal %w[Debit Credit Transfer], [ debit.type, credit.type, transfer.type ]
  end

  # -- type validation --------------------------------------------------------

  test "valid types are Credit, Debit, and Transfer" do
    assert_includes Transaction::TYPES, "Credit"
    assert_includes Transaction::TYPES, "Debit"
    assert_includes Transaction::TYPES, "Transfer"
    assert_equal 3, Transaction::TYPES.size
  end

  test "type error is localized in Dutch" do
    transaction = Debit.new(type: "Debit", debitor: accounts(:unknown), creditor: accounts(:unknown), amount: 1000)

    messages = I18n.with_locale(:nl) do
      transaction.valid?
      transaction.errors[:type]
    end

    assert_includes messages,
                    "moet alleen Debit zijn als de debiteur een eigenaar in het huishouden heeft"
  end

  test "type must be present" do
    transaction = Transaction.new(type: nil, amount: 1000)

    assert_not transaction.valid?
    assert_includes transaction.errors[:type], "can't be blank"
  end

  # -- debitor_is_us? (from Accountable) --------------------------------------

  test "debitor_is_us? returns true when debitor has a family owner" do
    assert_predicate transactions(:debit_grocery), :debitor_is_us?
  end

  test "debitor_is_us? returns false when debitor has no owner" do
    assert_not transactions(:credit_salary).debitor_is_us?
  end

  test "debitor_is_us? returns false when debitor is nil" do
    assert_not Transaction.new.debitor_is_us?
  end

  # -- creditor_is_us? (from Accountable) -------------------------------------

  test "creditor_is_us? returns true when creditor has a family owner" do
    assert_predicate transactions(:credit_salary), :creditor_is_us?
  end

  test "creditor_is_us? returns false when creditor has no owner" do
    assert_not transactions(:debit_grocery).creditor_is_us?
  end

  # -- determine_debit_credit_or_transfer_type callback -----------------------

  test "sets Transfer when both debitor and creditor are ours" do
    transaction = Transaction.new(
      debitor: accounts(:checking),
      creditor: accounts(:savings),
      amount: 10000
    )
    transaction.valid?

    assert_equal "Transfer", transaction.type
  end

  test "sets Credit when only creditor is ours" do
    transaction = Transaction.new(
      debitor: accounts(:employer),
      creditor: accounts(:checking),
      amount: 10000
    )
    transaction.valid?

    assert_equal "Credit", transaction.type
  end

  test "sets Debit when only debitor is ours" do
    transaction = Transaction.new(
      debitor: accounts(:checking),
      creditor: accounts(:albert_heijn),
      amount: 10000
    )
    transaction.valid?

    assert_equal "Debit", transaction.type
  end

  test "does not override type when already present" do
    transaction = Transaction.new(
      type: "Credit",
      debitor: accounts(:checking),
      creditor: accounts(:savings),
      amount: 10000
    )
    transaction.valid?

    assert_equal "Credit", transaction.type
  end

  # -- type_icon --------------------------------------------------------------

  test "type_icon returns credit icon for Credit" do
    assert_equal "\u2B07\uFE0F \u{1F7E5}", transactions(:credit_salary).type_icon
  end

  test "type_icon returns debit icon for Debit" do
    assert_equal "\u2B06\uFE0F \u{1F7E9}", transactions(:debit_grocery).type_icon
  end

  test "type_icon returns transfer icon for Transfer" do
    assert_equal "\u{1F504} \u25FB\uFE0F", transactions(:transfer_savings).type_icon
  end

  # -- filter scopes ----------------------------------------------------------

  class FilterScopes < ActiveSupport::TestCase
    test "by_type returns only transactions of that type" do
      results = Transaction.by_type("Credit")

      assert results.all? { |t| t.type == "Credit" }
      assert_includes results, transactions(:credit_salary)
      assert_not_includes results, transactions(:debit_grocery)
    end

    test "by_type with blank string returns all transactions" do
      assert_equal Transaction.count, Transaction.by_type("").count
    end

    test "by_type with nil returns all transactions" do
      assert_equal Transaction.count, Transaction.by_type(nil).count
    end

    test "by_category with 'none' returns only uncategorized transactions" do
      results = Transaction.by_category("none")

      assert results.all? { |t| t.category.nil? }
      assert_includes results, transactions(:uncategorized)
      assert_not_includes results, transactions(:debit_grocery)
    end

    test "by_category with an id returns transactions with that category" do
      category = categories(:supermarket)
      results = Transaction.by_category(category.id.to_s)

      assert_includes results, transactions(:debit_grocery)
      assert_not_includes results, transactions(:credit_salary)
    end

    test "by_category with blank string returns all transactions" do
      assert_equal Transaction.count, Transaction.by_category("").count
    end

    test "by_account returns transactions where account is debitor or creditor" do
      account = accounts(:checking)
      results = Transaction.by_account(account.id.to_s)

      assert results.all? { |t| t.debitor_account_id == account.id || t.creditor_account_id == account.id }
      assert_includes results, transactions(:debit_grocery)
      assert_includes results, transactions(:credit_salary)
    end

    test "by_account with blank string returns all transactions" do
      assert_equal Transaction.count, Transaction.by_account("").count
    end

    test "by_account with nil returns all transactions" do
      assert_equal Transaction.count, Transaction.by_account(nil).count
    end

    test "in_date_range with only from filters lower bound" do
      from = 2.days.ago.to_date.to_s
      results = Transaction.in_date_range(from, nil)

      assert results.all? { |t| t.interest_at >= 2.days.ago.beginning_of_day }
    end

    test "in_date_range with only to filters upper bound" do
      to = 2.days.ago.to_date.to_s
      results = Transaction.in_date_range(nil, to)

      assert results.all? { |t| t.interest_at <= 2.days.ago.end_of_day }
    end

    test "in_date_range with both bounds filters to range" do
      from = 5.days.ago.to_date.to_s
      to = 1.day.ago.to_date.to_s
      results = Transaction.in_date_range(from, to)

      assert results.all? { |t| t.interest_at >= 5.days.ago.beginning_of_day && t.interest_at <= 1.day.ago.end_of_day }
    end

    test "in_date_range with invalid from ignores lower bound" do
      results = Transaction.in_date_range("not-a-date", nil)

      assert_equal Transaction.count, results.count
    end

    test "in_date_range with invalid to ignores upper bound" do
      results = Transaction.in_date_range(nil, "not-a-date")

      assert_equal Transaction.count, results.count
    end
  end

  # -- consolidatable? --------------------------------------------------------

  class Consolidatable < ActiveSupport::TestCase
    test "returns true when category is nil" do
      assert_predicate transactions(:uncategorized), :consolidatable?
    end

    test "returns true when categorized transaction still has uncategorized remainder" do
      assert_predicate transactions(:debit_grocery), :consolidatable?
    end

    test "returns false when category is present and fully allocated" do
      assert_not transactions(:debit_bakery).consolidatable?
    end

    test "returns false when uncategorized transaction is fully allocated through splits" do
      transaction = transactions(:uncategorized)
      transaction.transaction_splits.create!(amount: transaction.amount, category: categories(:supermarket))

      assert_not transaction.reload.consolidatable?
    end
  end

  # -- default scope ----------------------------------------------------------

  test "default scope orders transactions by booked_at descending" do
    booked_dates = Transaction.all.map(&:booked_at)

    assert_equal booked_dates.sort.reverse, booked_dates
  end

  # -- associations -----------------------------------------------------------

  test "belongs_to debitor (optional)" do
    assert_instance_of Account, transactions(:debit_grocery).debitor
  end

  test "belongs_to creditor (optional)" do
    assert_instance_of Account, transactions(:debit_grocery).creditor
  end

  test "belongs_to category (optional)" do
    assert_instance_of Category, transactions(:debit_grocery).category
  end

  test "category can be nil" do
    assert_nil transactions(:uncategorized).category
  end

  test "has_many chattels" do
    assert_includes transactions(:debit_grocery).chattels, chattels(:one)
  end

  class WhenProofOfPurchaseAttached < ActiveSupport::TestCase
    fixtures :transactions, :accounts, :categories, :chattels

    test "proof_of_purchase can be attached and retrieved" do
      transaction = transactions(:debit_grocery)
      transaction.proof_of_purchase.attach(
        io: StringIO.new("pdf content"),
        filename: "receipt.pdf",
        content_type: "application/pdf"
      )

      assert_predicate transaction.proof_of_purchase, :attached?
      assert_equal "receipt.pdf", transaction.proof_of_purchase.filename.to_s
    end

    test "proof_of_purchase must be a pdf" do
      transaction = transactions(:debit_grocery)
      transaction.proof_of_purchase.attach(
        io: StringIO.new("plain text"),
        filename: "receipt.txt",
        content_type: "text/plain"
      )

      assert_not transaction.valid?
      assert_includes transaction.errors[:proof_of_purchase], I18n.t("activerecord.errors.messages.must_be_pdf")
    end
  end

  # -- searchable_transfers (from Linkable) -----------------------------------

  class SearchableTransfers < TransactionTest
    setup do
      @transaction = transactions(:debit_grocery)
    end

    test "returns empty relation when no query or amount given" do
      assert_empty @transaction.searchable_transfers
    end

    test "returns matching unlinked transfers for a query" do
      results = @transaction.searchable_transfers(query: "savings")

      assert_includes results, transactions(:transfer_savings)
    end

    test "excludes transfers already linked to this transaction" do
      results = @transaction.searchable_transfers(query: "groceries")

      assert_not_includes results, transactions(:transfer_for_grocery)
    end

    test "filters by amount" do
      results = @transaction.searchable_transfers(amount: "500.00")

      assert_includes results, transactions(:transfer_savings)
    end

    test "searchable transfers match an amount typed with a comma" do
      results = @transaction.searchable_transfers(amount: "500,00")

      assert_includes results, transactions(:transfer_savings)
    end

    test "searchable transfers return nothing for an unreadable amount" do
      assert_empty @transaction.searchable_transfers(amount: "abc")
    end

    test "returns empty relation when nothing matches" do
      assert_empty @transaction.searchable_transfers(query: "nonexistent")
    end
  end
end

class TransactionSearchTest < ActiveSupport::TestCase
  test "search finds a transaction by its amount in euros" do
    assert_includes Transaction.search("12.50"), transactions(:debit_bakery)
    assert_includes Transaction.search("12.5"), transactions(:debit_bakery)
    assert_not_includes Transaction.search("12.51"), transactions(:debit_bakery)
  end

  test "search finds a whole amount with two decimals" do
    assert_includes Transaction.search("3000.00"), transactions(:credit_salary)
  end

  test "search does not match a transaction without an amount" do
    transaction = transactions(:uncategorized)
    transaction.update_columns(amount: nil, note: "Without amount")

    assert_not_includes Transaction.search("0"), transaction
    assert_not_includes Transaction.search(".00"), transaction
  end
end

class TransactionSplittableTest < ActiveSupport::TestCase
  test "uncategorized scope excludes fully allocated split transactions" do
    transaction = transactions(:uncategorized)
    transaction.transaction_splits.create!(amount: transaction.amount, category: categories(:supermarket))

    assert_not Transaction.uncategorized.exists?(transaction.id)
  end

  test "split? returns false when no splits exist" do
    assert_not transactions(:uncategorized).split?
  end

  test "split? returns true when splits exist" do
    assert_predicate transactions(:debit_grocery), :split?
  end

  test "split_balance equals amount minus sum of split amounts" do
    transaction = transactions(:debit_grocery)
    expected = transaction.amount - transaction.transaction_splits.sum(:amount)

    assert_equal expected, transaction.split_balance
  end

  test "fully_split? returns true when split_balance is zero" do
    transaction = transactions(:debit_grocery)
    remaining = transaction.split_balance
    transaction.transaction_splits.create!(amount: remaining)

    assert_predicate transaction, :fully_split?
  end

  test "fully_split? returns false when split_balance is not zero" do
    assert_not transactions(:debit_grocery).fully_split?
  end

  test "fully_split? returns true when a remainder split covers the remaining balance" do
    transaction = transactions(:uncategorized)
    transaction.transaction_splits.create!(amount: 1000, category: categories(:supermarket))
    transaction.ensure_remainder_split

    assert_predicate transaction.reload, :fully_split?
  end

  test "uncategorized_amount returns only the untracked uncategorized remainder" do
    assert_equal 1000, transactions(:debit_grocery).uncategorized_amount
  end

  test "uncategorized_amount includes a nil-category remainder split" do
    transaction = transactions(:uncategorized)
    transaction.transaction_splits.create!(amount: 1000, category: categories(:supermarket))
    transaction.ensure_remainder_split

    assert_equal 1500, transaction.reload.uncategorized_amount
  end

  test "amount_for uses split rows including the remainder row" do
    transaction = transactions(:debit_grocery)
    transaction.ensure_remainder_split

    assert_equal 4000, transaction.amount_for(category: categories(:supermarket))
  end

  class RemainderSplit < ActiveSupport::TestCase
    test "ensure_remainder_split creates remainder when splits exist" do
      transaction = transactions(:uncategorized)
      transaction.transaction_splits.create!(amount: 1000, category: categories(:supermarket))

      transaction.ensure_remainder_split

      remainder = transaction.transaction_splits.find_by(remainder: true)

      assert remainder
      assert_equal 1500, remainder.amount
      assert_nil remainder.category
    end

    test "ensure_remainder_split uses transaction category for remainder" do
      transaction = transactions(:debit_grocery)
      transaction.ensure_remainder_split

      remainder = transaction.transaction_splits.find_by(remainder: true)

      assert remainder
      assert_equal transaction.category, remainder.category
    end

    test "ensure_remainder_split updates existing remainder amount" do
      transaction = transactions(:uncategorized)
      transaction.transaction_splits.create!(amount: 1000, category: categories(:supermarket))
      transaction.ensure_remainder_split

      transaction.transaction_splits.create!(amount: 500, category: categories(:bakery))
      transaction.ensure_remainder_split

      remainders = transaction.transaction_splits.where(remainder: true)

      assert_equal 1, remainders.count
      assert_equal 1000, remainders.first.amount
    end

    test "ensure_remainder_split removes remainder when fully covered by explicit splits" do
      transaction = transactions(:uncategorized)
      transaction.transaction_splits.create!(amount: 2500, category: categories(:supermarket))
      transaction.ensure_remainder_split

      remainders = transaction.transaction_splits.where(remainder: true)

      assert_equal 0, remainders.count
    end

    test "ensure_remainder_split removes remainder when no explicit splits exist" do
      transaction = transactions(:uncategorized)
      transaction.transaction_splits.create!(amount: 1000, category: categories(:supermarket))
      transaction.ensure_remainder_split

      transaction.transaction_splits.where(remainder: false).destroy_all
      transaction.ensure_remainder_split

      assert_equal 0, transaction.transaction_splits.count
    end
  end

  class TransactionUpdates < ActiveSupport::TestCase
    test "updating the amount adjusts the remainder split" do
      transaction = transactions(:debit_grocery)
      transaction.ensure_remainder_split

      transaction.update!(amount: 6000)

      assert_equal 2000, transaction.reload.transaction_splits.find_by(remainder: true).amount
    end

    test "updating the category adjusts the remainder split category" do
      transaction = transactions(:debit_grocery)
      transaction.ensure_remainder_split

      transaction.update!(category: categories(:bakery))

      assert_equal categories(:bakery), transaction.reload.transaction_splits.find_by(remainder: true).category
    end

    test "amount must cover explicit split amounts" do
      transaction = transactions(:debit_grocery)

      assert_not transaction.update(amount: 3500)
      assert_includes transaction.errors[:amount],
                      I18n.t("activerecord.errors.models.transaction.attributes.amount.must_cover_splits")
    end
  end
end

class TransactionChargingTest < ActiveSupport::TestCase
  setup do
    @appropriation = appropriations(:birthday_etienne)
  end

  test "a transfer cannot be charged" do
    assert_not transactions(:transfer_savings).update(appropriation: @appropriation)
  end

  test "a split transaction cannot be charged as a whole" do
    payment = transactions(:gift_payment)
    payment.transaction_splits.create!(amount: 1000, category: categories(:gifts))

    assert_not payment.update(appropriation: @appropriation)
  end

  test "a charged transaction cannot become a transfer" do
    payment = payment_between_our_own_accounts(appropriation: @appropriation)

    assert_not payment.update(type: "Transfer")
  end

  test "a transaction with charged parts cannot become a transfer" do
    payment = payment_between_our_own_accounts
    payment.transaction_splits.create!(amount: 1000, appropriation: @appropriation)

    assert_not payment.update(type: "Transfer")
  end

  test "#charged? when whole or any part is charged" do
    charged_part = payment_between_our_own_accounts
    charged_part.transaction_splits.create!(amount: 1000, appropriation: @appropriation)

    assert_not payment_between_our_own_accounts.charged?
    assert_predicate payment_between_our_own_accounts(appropriation: @appropriation), :charged?
    assert_predicate charged_part, :charged?
  end

  test "#whole_payment is the payment itself" do
    payment = transactions(:gift_payment)

    assert_equal payment, payment.whole_payment
  end

  test "replace_splits swaps the parts and rebuilds the remainder" do
    payment = transactions(:debit_grocery)

    assert payment.replace_splits([ { amount: 2000, category: categories(:groceries), note: nil } ])

    assert_equal [ 2000 ], payment.explicit_transaction_splits.pluck(:amount)
    assert_equal 3000, payment.transaction_splits.find_by(remainder: true).amount
  end

  test "replace_splits refuses a payment with a charged part" do
    payment = transactions(:debit_grocery)
    payment.explicit_transaction_splits.first.update!(appropriation: appropriations(:birthday_etienne))

    assert_not payment.replace_splits([ { amount: 100, category: categories(:groceries), note: nil } ])

    assert_includes payment.errors.full_messages.to_sentence, "charged"
    assert_equal 2, payment.explicit_transaction_splits.count
  end

  test "replace_splits names the splits in Dutch and Italian when a part is charged" do
    payment = transactions(:debit_grocery)
    payment.explicit_transaction_splits.first.update!(appropriation: appropriations(:birthday_etienne))
    payment.replace_splits([ { amount: 100, category: categories(:groceries), note: nil } ])

    nl, it = %i[nl it].map { |locale| I18n.with_locale(locale) { payment.errors.full_messages.first } }

    assert_match(/\ASplitsingen kunnen niet .* begrotingspost/, nl)
    assert_match(/\ASuddivisioni non possono .* imputata/, it)
  end

  test "replace_splits refuses a transfer with the books' reason" do
    transfer = transactions(:transfer_savings)

    assert_not transfer.replace_splits([ { amount: 100, category: categories(:groceries), note: nil } ])

    assert_includes transfer.errors.full_messages.to_sentence, "Transfer"
  end

  test "replace_splits leaves the old parts when one new part is refused" do
    payment = transactions(:debit_grocery)
    before = payment.transaction_splits.order(:id).pluck(:id, :amount)

    assert_not payment.replace_splits([ { amount: 100, category: categories(:groceries), note: nil },
                                        { amount: 99_999, category: categories(:household), note: nil } ])

    assert_equal before, payment.transaction_splits.order(:id).pluck(:id, :amount)
  end

  private

  # Booked as a Debit although both accounts are ours, so only the charge can stop it becoming a Transfer.
  def payment_between_our_own_accounts(appropriation: nil)
    Transaction.create!(
      type: "Debit", debitor: accounts(:checking), creditor: accounts(:savings), amount: 4000,
      booked_at: Time.current, interest_at: Time.current, appropriation:
    )
  end
end
