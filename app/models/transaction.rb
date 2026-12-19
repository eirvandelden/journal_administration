# Represents a financial transaction between accounts
#
# Transactions are single-table inheritance with three types: Credit, Debit, Transfer.
# The type is automatically determined by which accounts have household owners.
class Transaction < ApplicationRecord
  include Accountable
  include Categorizable
  include Chargeable
  include Importable
  include Linkable
  include Searchable
  include PdfAttachmentValidatable
  include Splittable
  include Monetary

  monetary :amount, :original_balance_after_mutation

  searchable_on :note, :original_note

  # Overrides the default Searchable scope to also match by amount
  #
  # @param query [String] The search query
  # @return [ActiveRecord::Relation]
  scope :search, ->(query) {
    return none if query.blank?

    sanitized = "%#{sanitize_sql_like(query.to_s.strip)}%"
    t = arel_table
    text_conditions = searchable_columns.map { |col| t[col].matches(sanitized) }
    where(text_conditions.reduce(:or)).or(
      where("amount IS NOT NULL AND printf('%.2f', amount / 100.0) LIKE ?", sanitized)
    ).limit(10)
  }

  TYPES = %w[Credit Debit Transfer].freeze

  default_scope { order(booked_at: :desc) }

  scope :by_type,       ->(type) { where(type: type) if type.present? }
  scope :by_category,   ->(id) { id == "none" ? where(category: nil) : where(category_id: id) if id.present? }
  scope :by_account,    ->(id) { where(debitor_account_id: id).or(where(creditor_account_id: id)) if id.present? }
  scope :in_date_range, ->(from, to) {
    rel = all
    from_date = klass.send(:parse_filter_date, from)
    to_date = klass.send(:parse_filter_date, to)

    rel = rel.where("interest_at >= ?", from_date.beginning_of_day) if from_date
    rel = rel.where("interest_at <= ?", to_date.end_of_day) if to_date
    rel
  }

  belongs_to :debitor, class_name: "Account", foreign_key: "debitor_account_id", optional: true
  belongs_to :creditor, class_name: "Account", foreign_key: "creditor_account_id", optional: true
  belongs_to :category, optional: true
  has_many :chattels, foreign_key: :purchase_transaction_id
  has_one :receipt, foreign_key: :payment_id, dependent: :nullify
  has_one_attached :proof_of_purchase

  scope :uncategorized, -> { where(Transaction.send(:uncategorized_clause)) }

  before_validation :determine_debit_credit_or_transfer_type

  validates :type, inclusion: { in: TYPES, message: :invalid_type }, presence: true
  validates_pdf_attachment_of :proof_of_purchase
  validate :check_transfer_type_through_account_owners
  validate :transfer_must_not_be_charged
  validate :split_must_be_charged_per_part

  # Returns true when some portion of the transaction remains uncategorized.
  #
  # @return [Boolean]
  #: () -> bool
  def consolidatable? = uncategorized_amount.positive?

  # Whether the transaction, or any of its parts, counts against an appropriation
  #
  # @return [Boolean]
  #: () -> bool
  def charged? = appropriation_id.present? || charged_parts.exists?

  # The payment a charge belongs to; a payment charged as a whole is its own
  #: () -> Transaction
  def whole_payment = self

  # The appropriations its parts are charged to, each once, by part number; reads the parts already loaded
  #: () -> Array[Appropriation]
  def appropriations_of_parts = transaction_splits.sort_by(&:id).filter_map(&:appropriation).uniq

  # Returns an emoji representation of the transaction type
  #
  # @return [String] emoji icon (e.g., "⬇️ 🟥" for Credit)
  #: () -> String?
  def type_icon
    case self.type
    when "Credit"
      "⬇️ 🟥"
    when "Debit"
      "⬆️ 🟩"
    when "Transfer"
      "🔄 ◻️"
    end
  end

  private

  def self.parse_filter_date(value)
    return if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
  private_class_method :parse_filter_date

  def self.uncategorized_clause
    <<~SQL.squish
      (
        transactions.category_id IS NULL
        AND NOT EXISTS (
          SELECT 1
          FROM transaction_splits
          WHERE transaction_splits.transaction_id = transactions.id
        )
      )
      OR EXISTS (
        SELECT 1
        FROM transaction_splits
        WHERE transaction_splits.transaction_id = transactions.id
          AND transaction_splits.category_id IS NULL
      )
      OR EXISTS (
        SELECT 1
        FROM transaction_splits
        WHERE transaction_splits.transaction_id = transactions.id
        GROUP BY transaction_splits.transaction_id
        HAVING transactions.amount > SUM(transaction_splits.amount)
      )
    SQL
  end
  private_class_method :uncategorized_clause

  # Determines transaction type based on account ownership
  #
  # Sets the type to Transfer if both accounts have household owners,
  # Credit if the creditor has a household owner, or Debit if the debitor does.
  #
  # @return [void]
  def determine_debit_credit_or_transfer_type
    # Is the debitor account household-owned? This is a Debit Transaction.
    # Is the creditor account household-owned? This is a Credit Transaction.
    # Are both household-owned? This is a Transfer Transaction.
    return if type.present?
    return self.type = "Transfer" if debitor_is_us? && creditor_is_us?
    return self.type = "Credit" if creditor_is_us?
    self.type        = "Debit" if debitor_is_us?
  end

  def check_transfer_type_through_account_owners
    if type == "Transfer"
      unless debitor_is_us? && creditor_is_us?
        errors.add(:type, :transfer_needs_household_accounts)
      end
    elsif type == "Debit"
      unless debitor_is_us?
        errors.add(:type, :debit_needs_household_debitor)
      end
    elsif type == "Credit"
      unless creditor_is_us?
        errors.add(:type, :credit_needs_household_creditor)
      end
    end
  end

  # Refuses a charge on a Transfer, including a charged transaction becoming one.
  # Checks the type string: after update(type: "Transfer") the object in memory is still a Debit.
  def transfer_must_not_be_charged
    return unless type == "Transfer"

    errors.add(:appropriation, :must_not_be_transfer) if appropriation_id.present?
    errors.add(:type, :has_charged_parts) if charged_parts.exists?
  end

  # Parts of this transaction that count against an appropriation
  def charged_parts = transaction_splits.where.not(appropriation_id: nil)

  # Refuses charging a split transaction whole, so the same euro is not charged twice
  def split_must_be_charged_per_part
    errors.add(:appropriation, :charge_parts_instead) if appropriation_id.present? && split?
  end
end
