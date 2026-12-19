require "test_helper"
require_relative "../../test_helpers/assistant_tool_calls"
require_relative "../../test_helpers/appropriation_payments"

class Assistant::FindTransactionsTest < ActiveSupport::TestCase
  include AssistantToolCalls
  include AppropriationPayments

  test "filters by type, category, account and period" do
    text = said(find(type: "Transfer", category_id: categories(:transfer).id, account_id: accounts(:savings).id,
      start_date: 5.days.ago.to_date.to_s, end_date: Date.current.to_s))

    assert_includes text, "#{transactions(:transfer_savings).id}: Transfer"
    assert_not_includes text, "Debit"
  end

  test "lists only uncategorized ones when asked" do
    text = said(find(uncategorized: true))

    assert_includes text, "#{transactions(:uncategorized).id}: Debit"
    assert_not_includes text, "#{transactions(:transfer_savings).id}: "
  end

  test "searches note and amount" do
    assert_includes said(find(query: "Groceries at AH")), "#{transactions(:debit_grocery).id}: "
    assert_includes said(find(query: "50.00")), "#{transactions(:debit_grocery).id}: "
  end

  test "refuses a period that ends before it starts" do
    response = find(start_date: "2026-09-02", end_date: "2026-09-01")

    assert refused_response?(response)
    assert_includes said(response), "cannot end before it starts"
  end

  test "names the appropriation of a payment charged whole" do
    credit(500, note: "Whole").update!(appropriation: appropriations(:sinterklaas_chiara))

    assert_includes said(find(query: "Whole")), "charged to Sinterklaas Chiara 2026 - Whole"
  end

  test "names each appropriation its parts are charged to once" do
    payment = credit(1_000, note: "Parts")
    [ appropriations(:sinterklaas_chiara), appropriations(:sinterklaas_cosimo), appropriations(:sinterklaas_chiara) ]
      .each do |appropriation|
        payment.transaction_splits.create!(amount: 100, category: categories(:gifts), appropriation:)
      end

    assert_includes said(find(query: "Parts")),
      "parts charged to Sinterklaas Chiara 2026, Sinterklaas Cosimo 2026 - Parts"
  end

  test "prints an uncharged payment as before" do
    assert_match(/Groceries at AH\z/, said(find(query: "Groceries at AH")).lines.first.strip)
    assert_not_includes said(find(query: "Groceries at AH")), "charged"
  end

  private

  def find(**filters) = Assistant::FindTransactions.call(**filters, server_context: nil)
end
