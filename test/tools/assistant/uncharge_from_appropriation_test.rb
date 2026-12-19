require "test_helper"
require_relative "../../test_helpers/assistant_tool_calls"
require_relative "../../test_helpers/appropriation_payments"

class Assistant::UnchargeFromAppropriationTest < ActiveSupport::TestCase
  include AssistantToolCalls
  include AppropriationPayments

  setup { @appropriation = appropriations(:sinterklaas_chiara) }

  test "answers plainly when the payment is not charged" do
    payment = credit(500, note: "Plain")

    response = uncharge(payment.id)

    assert_not refused_response?(response)
    assert_equal "Transaction ##{payment.id} was not charged.", said(response)
  end

  test "answers plainly for a split payment named whole" do
    payment = credit(1_000, note: "Split")
    payment.transaction_splits.create!(amount: 400, category: categories(:gifts), appropriation: @appropriation)

    assert_equal "Transaction ##{payment.id} was not charged.", said(uncharge(payment.id))
  end

  test "answers plainly for a transfer" do
    transfer = transactions(:transfer_savings)
    before = transfer.updated_at

    assert_equal "Transaction ##{transfer.id} was not charged.", said(uncharge(transfer.id))
    assert_equal before, transfer.reload.updated_at
  end

  test "answers plainly when the part is not charged" do
    payment = credit(1_000, note: "Split")
    part = payment.transaction_splits.create!(amount: 400, category: categories(:gifts))

    assert_equal "Part ##{part.id} of transaction ##{payment.id} was not charged.",
      said(uncharge(payment.id, part.id))
  end

  test "answers plainly for the remainder part" do
    payment = credit(1_000, note: "Split")
    payment.transaction_splits.create!(amount: 400, category: categories(:gifts))
    remainder = payment.transaction_splits.create!(amount: 600, category: categories(:gifts), remainder: true)

    assert_equal "Part ##{remainder.id} of transaction ##{payment.id} was not charged.",
      said(uncharge(payment.id, remainder.id))
  end

  test "refuses a part of another payment" do
    payment = credit(1_000, note: "One")
    other = credit(1_000, note: "Two")
    part = other.transaction_splits.create!(amount: 400, category: categories(:gifts), appropriation: @appropriation)

    response = uncharge(payment.id, part.id)

    assert refused_response?(response)
    assert_equal "Transaction ##{payment.id} has no part ##{part.id}.", said(response)
    assert_equal @appropriation, part.reload.appropriation
  end

  test "refuses an unknown transaction" do
    response = uncharge(0)

    assert refused_response?(response)
    assert_equal "No transaction #0 exists.", said(response)
  end

  test "uncharging a part leaves the other parts charged" do
    payment = credit(1_000, note: "Split")
    first = payment.transaction_splits.create!(amount: 400, category: categories(:gifts), appropriation: @appropriation)
    second = payment.transaction_splits.create!(amount: 300, category: categories(:gifts),
      appropriation: @appropriation)

    uncharge(payment.id, first.id)

    assert_nil first.reload.appropriation
    assert_equal @appropriation, second.reload.appropriation
  end

  test "uncharges a refund and prints its amount with a minus" do
    refund = debit(150, note: "Returned")
    refund.update!(appropriation: @appropriation)

    assert_equal "Uncharged -1.50 from Sinterklaas Chiara 2026, which has 75.00 left.", said(uncharge(refund.id))
  end

  test "answers the balance left after uncharging" do
    payment = credit(500, note: "Present")
    payment.update!(appropriation: @appropriation)
    credit(700, note: "Other").update!(appropriation: @appropriation)

    text = said(uncharge(payment.id))

    assert_includes text, "which has #{format('%.2f', Appropriation.find(@appropriation.id).balance / 100.0)} left."
    assert_includes text, "which has 68.00 left."
  end

  test "passes on the books' refusal" do
    payment = credit(500, note: "Present")
    payment.update!(appropriation: @appropriation)
    payment.update_columns(type: "Transfer")

    response = uncharge(payment.id)

    assert refused_response?(response)
    assert_equal @appropriation, payment.reload.appropriation
  end

  private

  def uncharge(transaction_id, transaction_split_id = nil)
    Assistant::UnchargeFromAppropriation.call(transaction_id:, transaction_split_id:, server_context: nil)
  end
end
