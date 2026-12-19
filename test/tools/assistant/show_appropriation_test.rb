require "test_helper"
require_relative "../../test_helpers/assistant_tool_calls"
require_relative "../../test_helpers/appropriation_payments"

class Assistant::ShowAppropriationTest < ActiveSupport::TestCase
  include AssistantToolCalls
  include AppropriationPayments

  setup { @appropriation = appropriations(:sinterklaas_chiara) }

  test "prints a refund with a minus, so the lines add up to what is charged" do
    credit(1_000, note: "Present").update!(appropriation: @appropriation)
    debit(150, note: "Returned").update!(appropriation: @appropriation)

    text = show

    assert_includes text, "-1.50 from Spaarrekening to Unknown Account - Returned"
    assert_includes text, "charged 8.50"
  end

  test "prints an undated charge last as no date" do
    undated = credit(500, note: "Undated")
    undated.update!(appropriation: @appropriation)
    undated.update_columns(booked_at: nil)
    credit(700, note: "Dated").update!(appropriation: @appropriation)

    lines = show.lines

    assert_includes lines.second, "Dated"
    assert_match(/\Ano date: 5\.00/, lines.third)
  end

  test "says nothing is charged yet" do
    assert_match(/, left 75\.00\nNothing is charged to it yet\.\z/, show)
  end

  test "refuses an unknown appropriation" do
    response = Assistant::ShowAppropriation.call(appropriation_id: 9999, server_context: nil)

    assert refused_response?(response)
    assert_equal "No appropriation #9999 exists.", said(response)
  end

  private

  def show = said(Assistant::ShowAppropriation.call(appropriation_id: @appropriation.id, server_context: nil))
end
