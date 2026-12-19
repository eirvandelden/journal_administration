require "test_helper"
require_relative "../test_helpers/assistant_requests"
require_relative "../test_helpers/appropriation_payments"

class AssistantAppropriationsTest < ActionDispatch::IntegrationTest
  include AssistantRequests
  include AppropriationPayments

  setup do
    host! "localhost"
    @user = users(:admin)
    @user.regenerate_assistant_token
    @appropriation = appropriations(:sinterklaas_chiara)
    @payment = credit(299, note: "Action")
    @payment.update!(appropriation: @appropriation)
    @split_payment = credit(10_000, note: "H&M")
    @part = @split_payment.transaction_splits.create!(amount: 400, category: categories(:gifts))
    @part.update!(appropriation: @appropriation)
  end

  test "the assistant shows an appropriation with its charges" do
    text = ask_assistant("show_appropriation", appropriation_id: @appropriation.id)

    assert_includes text, "#{@appropriation.id}: Sinterklaas for Chiara, budget year 2026, appropriated 75.00, " \
      "charged 6.99, left 68.01"
    assert_includes text, "2026-10-20: 2.99 from Unknown Account to Spaarrekening - Action " \
      "(transaction ##{@payment.id})"
    assert_includes text, "4.00 from Unknown Account to Spaarrekening - H&M " \
      "(transaction ##{@split_payment.id}, part ##{@part.id})"
  end

  test "the assistant uncharges a payment and is told what is left" do
    text = ask_assistant("uncharge_from_appropriation", transaction_id: @payment.id)

    assert_equal "Uncharged 2.99 from Sinterklaas Chiara 2026, which has 71.00 left.", text
    assert_nil @payment.reload.appropriation
    assert_equal categories(:gifts), @payment.category
    assert_equal @appropriation, @part.reload.appropriation
  end

  test "the assistant uncharges one part of a split payment" do
    other = @split_payment.transaction_splits.create!(amount: 100, category: categories(:gifts),
      appropriation: appropriations(:sinterklaas_cosimo))

    ask_assistant("uncharge_from_appropriation", transaction_id: @split_payment.id, transaction_split_id: @part.id)

    assert_nil @part.reload.appropriation
    assert_equal appropriations(:sinterklaas_cosimo), other.reload.appropriation
  end

  test "finding transactions names the appropriation a payment is charged to" do
    text = ask_assistant("find_transactions", query: "Action")

    assert_includes text, "charged to Sinterklaas Chiara 2026 - Action"
  end
end
