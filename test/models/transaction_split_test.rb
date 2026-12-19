require "test_helper"
require_relative "../test_helpers/appropriation_payments"

class TransactionSplitTest < ActiveSupport::TestCase
  class Charging < ActiveSupport::TestCase
    include AppropriationPayments

    test "#charge_amount takes its sign from its payment" do
      credit_part = credit(1_000, note: "In").transaction_splits.create!(amount: 400, category: categories(:gifts))
      debit_part = debit(1_000, note: "Back").transaction_splits.create!(amount: 400, category: categories(:gifts))

      assert_equal [ 400, -400 ], [ credit_part.charge_amount, debit_part.charge_amount ]
    end
  end

  class AmountValidations < ActiveSupport::TestCase
    test "amount must be present" do
      split = TransactionSplit.new(financial_transaction: transactions(:debit_grocery), amount: nil)

      assert_not split.valid?
      assert_includes split.errors[:amount], "can't be blank"
    end

    test "accepts an amount typed with a comma" do
      split = TransactionSplit.new(
        financial_transaction: transactions(:uncategorized), category: categories(:supermarket), amount: "12,34"
      )

      assert_predicate split, :valid?
      assert_equal 1234, split.amount
    end

    test "amount must be greater than zero" do
      split = TransactionSplit.new(financial_transaction: transactions(:debit_grocery), amount: 0)

      assert_not split.valid?
      assert_includes split.errors[:amount], "must be greater than 0"
    end

    test "refuses more than the balance in cents" do
      split = TransactionSplit.new(financial_transaction: transactions(:debit_grocery), amount: 99999)

      assert_not split.valid?
      assert_includes split.errors[:amount],
I18n.t("activerecord.errors.models.transaction_split.attributes.amount.exceeds_transaction")
    end

    test "amount within split_balance is valid on create" do
      split = TransactionSplit.new(
        financial_transaction: transactions(:uncategorized),
        category: categories(:supermarket),
        amount: 1000
      )

      assert_predicate split, :valid?
    end

    test "database rejects non-positive amounts" do
      assert_raises ActiveRecord::StatementInvalid do
        TransactionSplit.insert_all!([
          {
            transaction_id: transactions(:uncategorized).id,
            amount: 0,
            created_at: Time.current,
            updated_at: Time.current
          }
        ])
      end
    end
  end

  class Associations < ActiveSupport::TestCase
    test "belongs to transaction" do
      assert_equal transactions(:debit_grocery), transaction_splits(:split_grocery_supermarket).financial_transaction
    end

    test "transfer transactions cannot be split" do
      split = TransactionSplit.new(
        financial_transaction: transactions(:transfer_savings),
        amount: 1000
      )

      assert_not split.valid?
      assert_includes split.errors[:financial_transaction],
I18n.t("activerecord.errors.models.transaction_split.attributes.financial_transaction.must_not_be_transfer")
    end

    test "category is optional" do
      split = TransactionSplit.new(
        financial_transaction: transactions(:uncategorized),
        amount: 1000,
        category: nil
      )

      assert_predicate split, :valid?
    end

    test "belongs to category when set" do
      assert_equal categories(:supermarket), transaction_splits(:split_grocery_supermarket).category
    end
  end

  class AmountOnUpdate < ActiveSupport::TestCase
    test "amount can be updated within remaining balance" do
      split = transaction_splits(:split_grocery_supermarket)
      split.amount = 2000

      assert_predicate split, :valid?
    end

    test "amount cannot be updated to exceed transaction amount" do
      split = transaction_splits(:split_grocery_supermarket)
      split.amount = 99_999

      assert_not split.valid?
      assert_includes split.errors[:amount],
I18n.t("activerecord.errors.models.transaction_split.attributes.amount.exceeds_transaction")
    end
  end

  class Charging < ActiveSupport::TestCase
    setup do
      @appropriation = appropriations(:birthday_etienne)
      @payment = transactions(:gift_payment)
    end

    test "a remainder split cannot be charged" do
      @payment.transaction_splits.create!(amount: 1000, category: categories(:gifts))
      @payment.ensure_remainder_split
      remainder = @payment.transaction_splits.find_by!(remainder: true)

      assert_not remainder.update(appropriation: @appropriation)
    end

    test "a split cannot be added to a transaction charged as a whole" do
      @payment.update!(appropriation: @appropriation)

      split = @payment.transaction_splits.build(amount: 1000, category: categories(:gifts))

      assert_not split.valid?
      assert_includes split.errors.attribute_names, :financial_transaction
    end
  end

  test "#whole_payment is the payment it splits" do
    payment = transactions(:webshop_sinterklaas)
    split = payment.transaction_splits.create!(amount: 2000, category: categories(:gifts))

    assert_equal payment, split.whole_payment
  end
end
