# Lets a payment, or one part of it, count against an appropriation
#
# Charging never touches the category: the monthly budget keeps counting it as before.
# Every chargeable answers `whole_payment`, the transaction it belongs to.
module Chargeable
  extend ActiveSupport::Concern

  CHARGE_SIGNS = { "Credit" => 1, "Debit" => -1 }.freeze

  included do
    belongs_to :appropriation, optional: true
  end

  # What it counts against its appropriation in cents: a credit adds, a debit (a refund) subtracts, a transfer nothing
  #: () -> Integer
  def charge_amount = amount * CHARGE_SIGNS.fetch(whole_payment.type, 0)
end
