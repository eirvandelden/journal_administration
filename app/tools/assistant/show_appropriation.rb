# Shows an assistant one appropriation and every charge on it
module Assistant
  class ShowAppropriation < Tool
    description "Show one appropriation with every payment and part of a payment charged to it, earliest " \
      "first. A returned item prints with a minus."
    annotations read_only_hint: true
    input_schema(
      properties: { appropriation_id: { type: "integer", description: "The number identifying the appropriation" } },
      required: [ "appropriation_id" ]
    )

    # Mirrors appropriations#show
    #: (appropriation_id: Integer, server_context: untyped) -> MCP::Tool::Response
    def self.call(appropriation_id:, server_context:)
      appropriation = Appropriation.includes(:person).find_by(id: appropriation_id)
      return problem("No appropriation ##{appropriation_id} exists.") if appropriation.nil?

      charges = appropriation.charges
      lines = charges.empty? ? [ "Nothing is charged to it yet." ] : charges.map { |charge| line(charge) }
      answer([ header(appropriation), *lines ].join("\n"))
    end

    #: (Appropriation appropriation) -> String
    def self.header(appropriation)
      "#{appropriation.id}: #{appropriation.purpose} for #{appropriation.recipient_name}, " \
        "budget year #{appropriation.budget_year}, appropriated #{euros(appropriation.amount)}, " \
        "charged #{euros(appropriation.charged)}, left #{euros(appropriation.balance)}"
    end
    private_class_method :header

    #: ((Transaction | TransactionSplit) charge) -> String
    def self.line(charge)
      payment = charge.whole_payment
      part = ", part ##{charge.id}" if charge.is_a?(TransactionSplit)
      "#{payment.booked_at&.to_date || 'no date'}: #{euros(charge.charge_amount)} from #{payment.debitor&.name} " \
        "to #{payment.creditor&.name} - #{payment.note} (transaction ##{payment.id}#{part})"
    end
    private_class_method :line
  end
end
