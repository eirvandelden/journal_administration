# Lets an assistant clear the charge on a payment, or on one part of a split payment
module Assistant
  class UnchargeFromAppropriation < Tool
    description "Clear the charge of a payment to an appropriation. For a split payment, name the part with " \
      "transaction_split_id. The payment and its category stay. A payment or part that is not charged is " \
      "left as it is."
    annotations idempotent_hint: true
    input_schema(
      properties: {
        transaction_id: { type: "integer", description: "The number identifying the payment" },
        transaction_split_id: { type: "integer", description: "The number identifying one part of a split payment" }
      },
      required: [ "transaction_id" ]
    )

    # Mirrors transactions/appropriation_charges#destroy and transaction_splits/appropriation_charges#destroy
    #: (transaction_id: Integer, server_context: untyped, ?transaction_split_id: Integer?) -> MCP::Tool::Response
    def self.call(transaction_id:, server_context:, transaction_split_id: nil)
      transaction = Transaction.find_by(id: transaction_id)
      return problem("No transaction ##{transaction_id} exists.") if transaction.nil?

      chargeable = chargeable_in(transaction, transaction_split_id)
      return chargeable if chargeable.is_a?(MCP::Tool::Response)
      return not_charged(transaction, transaction_split_id) if chargeable.appropriation.nil?

      uncharge(chargeable)
    end

    # The payment itself, or the named part of it; a refusal when the part is not the payment's
    #: (Transaction, Integer?) -> (MCP::Tool::Response | Transaction | TransactionSplit)
    def self.chargeable_in(transaction, transaction_split_id)
      transaction_split_id ? part_of(transaction, transaction_split_id) : transaction
    end
    private_class_method :chargeable_in

    #: (Transaction transaction, Integer? transaction_split_id) -> MCP::Tool::Response
    def self.not_charged(transaction, transaction_split_id)
      return answer("Transaction ##{transaction.id} was not charged.") unless transaction_split_id

      answer("Part ##{transaction_split_id} of transaction ##{transaction.id} was not charged.")
    end
    private_class_method :not_charged

    # Clears the charge, or passes on why the books refuse it
    #: ((Transaction | TransactionSplit) chargeable) -> MCP::Tool::Response
    def self.uncharge(chargeable)
      appropriation = chargeable.appropriation
      return refusal(chargeable) unless chargeable.update(appropriation: nil)

      answer("Uncharged #{euros(chargeable.charge_amount)} from #{appropriation}, " \
        "which has #{euros(appropriation.balance)} left.")
    end
    private_class_method :uncharge
  end
end
