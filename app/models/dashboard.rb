# Provides financial dashboard data over a date range
#
# Aggregates all family transactions by category, calculates totals, and determines
# profit/loss. Uses STI types (Debit/Credit) to identify family transactions without
# requiring a specific account.
class Dashboard
  # Planned and spent debit cents of the active budget
  BudgetSummary = Data.define(
    :planned,  #: Integer
    :spent     #: Integer
  )

  class BudgetSummary
    # Cents still to spend; negative when overspent
    #: () -> Integer
    def left = planned - spent
  end

  # @return [DateRange] The date range for the dashboard
  attr_reader :date_range #: DateRange

  # Initializes a new dashboard
  #
  # @param date_range [DateRange, nil] A ready-made span (overrides everything else)
  # @param filter [String, nil] Date range filter (e.g., "last_month", "year_to_date")
  # @param start_date [String, Date, nil] Custom start date (overrides filter)
  # @param end_date [String, Date, nil] Custom end date (overrides filter)
  #: (?date_range: DateRange?, ?filter: String?, ?start_date: (String | Date)?, ?end_date: (String | Date)?) -> void
  def initialize(date_range: nil, filter: nil, start_date: nil, end_date: nil)
    @date_range = date_range || custom_date_range(start_date, end_date) || DateRange.from_filter(filter)
  end

  # Returns debit transactions grouped by category with totals
  #
  # @return [Hash{Category => Integer}] Categories mapped to debit cents
  #: () -> Hash[Category?, Integer]
  def debit_transactions
    @debit_transactions ||= grouped_transactions_for(Debit)
  end

  # Returns credit transactions grouped by category with totals
  #
  # @return [Hash{Category => Integer}] Categories mapped to credit cents
  #: () -> Hash[Category?, Integer]
  def credit_transactions
    @credit_transactions ||= grouped_transactions_for(Credit)
  end

  # Calculates total debit amount
  #
  # @return [Integer] Sum of all debit transactions, in cents
  #: () -> Integer
  def debit_total
    debit_transactions.values.sum
  end

  # Calculates total credit amount (excluding transfers)
  #
  # @return [Integer] Sum of all credit transactions, in cents
  #: () -> Integer
  def credit_sub_total
    credit_transactions.values.sum
  end

  # Returns ordered category name labels derived from credit_transactions
  #
  # @return [Array<String>] Category names; nil category maps to the uncategorized label
  #: () -> Array[String]
  def chart_labels
    credit_transactions.keys.map { |category| category&.name || I18n.t("common.uncategorized") }
  end

  # Returns historical-average spending per category scaled to the selected period
  #
  # Lookback period is one year ending the day before date_range.start_date.
  # Each average is: (sum_over_lookback / 365) × selected_days, divided exactly and
  # rounded once to whole cents.
  #
  # @return [Array<Integer>] Scaled averages in cents, in the same order as chart_labels
  #: () -> Array[Integer]
  def historical_averages
    lookback = lookback_date_range
    totals = grouped_transactions_for(Credit, range: lookback)

    credit_transactions.keys.map do |category|
      (Rational(totals[category] || 0, 365) * date_range.days).round
    end
  end

  # Calculates profit or loss (debit - credit)
  #
  # @return [Integer] Profit if positive, loss if negative, in cents
  #: () -> Integer
  def profit_or_loss
    debit_total - credit_sub_total
  end

  # Returns the budget covering the selected date range, if any.
  #
  # @return [Budget, nil]
  #: () -> Budget?
  def active_budget
    @active_budget ||= Budget
      .where("starts_at <= ?", date_range.start_date)
      .where("ends_at IS NULL OR ends_at >= ?", date_range.end_date)
      .order(starts_at: :desc)
      .first
  end

  # Returns budget amounts per parent category keyed by Category, scaled from the
  # budget's stored monthly amount to the number of months in the selected date range.
  #
  # @return [Hash{Category => Integer}] cents
  #: () -> Hash[Category, Integer]
  def budget_amounts
    return {} unless active_budget

    @budget_amounts ||= active_budget.budget_categories
      .includes(:category)
      .each_with_object({}) do |budget_category, amounts|
        next if budget_category.category.transfer?

        amounts[budget_category.category] = (budget_category.amount * date_range.month_count).round
      end
  end

  # What the active budget plans to spend and what the debit categories spent, for the date range
  #
  # Built from budget_amounts and budget_actuals, so refunds and splits count as they do on the dashboard.
  #
  # @return [BudgetSummary, nil] nil without an active budget
  #: () -> BudgetSummary?
  def budget_summary
    return unless active_budget

    planned = budget_amounts.select { |category, _| category.debit? }.values.sum
    spent = budget_actuals.select { |category, _| category.debit? }.values.sum
    BudgetSummary.new(planned:, spent:)
  end

  # Returns the months the pickers offer, newest first
  #
  # Runs from the first booked month (or the span's first month) through the last booked month,
  # the current month or the span's last month, whichever is latest.
  #
  # @return [Array<Date>] First days of months
  #: () -> Array[Date]
  def selectable_months
    @selectable_months ||= begin
      first_month = [ first_booked_on, period_start ].compact.min.beginning_of_month
      last_month = [ last_booked_on, Date.current, period_end ].compact.max.beginning_of_month

      (0..months_between(first_month, last_month)).map { |offset| (first_month >> offset) }.reverse
    end
  end

  # The first day of the date range
  #
  # @return [Date]
  #: () -> Date
  def period_start
    date_range.start_date.to_date
  end

  # The last day of the date range
  #
  # @return [Date]
  #: () -> Date
  def period_end
    date_range.end_date.to_date
  end

  # Calculates total credit including profit/loss adjustment
  #
  # @return [Integer] Credit subtotal plus profit/loss, in cents
  #: () -> Integer
  def credit_total
    credit_sub_total + profit_or_loss
  end

  # Returns each category's net amount for budget comparison: its debit total minus
  # its credit total, so a refund offsets the spending it was refunding.
  #
  # @return [Hash{Category => Integer}] cents
  #: () -> Hash[Category, Integer]
  def budget_actuals
    @budget_actuals ||= (debit_transactions.keys | credit_transactions.keys).compact.index_with do |category|
      debit_transactions[category].to_i - credit_transactions[category].to_i
    end
  end

  private

  def custom_date_range(start_date, end_date)
    return unless start_date.present? && end_date.present?

    DateRange.from_dates(start_date, end_date)
  end

  def grouped_transactions_for(transaction_class, range: date_range)
    scope = transaction_class.where(booked_at: range.to_range)

    transactions = unsplit_transactions_for(scope).merge(split_transactions_for(scope)) { |_key, left, right|
 left + right }
    transactions[nil] = transactions.fetch(nil, 0) + remaining_split_balance_for(scope)

    category_ids = transactions.keys.compact
    categories = Category.where(id: category_ids).includes(:parent_category).index_by(&:id)

    transactions_by_category = transactions.transform_keys { |category_id| categories[category_id] }

    transactions_by_parent = transactions_by_category.each_with_object({}) do |(category, amount), result|
      parent = category&.parent_category || category
      result[parent] = (result[parent] || 0) + amount
    end

    Category.sort_by_hierarchy(transactions_by_parent)
  end

  def unsplit_transactions_for(scope)
    scope
      .where.missing(:transaction_splits)
      .group(:category_id)
      .sum(:amount)
      .except(transfer_category_id)
  end

  def transfer_category_id
    @transfer_category_id ||= Category.find_by(name: Category::TRANSFER_NAME)&.id
  end

  def split_transactions_for(scope)
    scope
      .joins(:transaction_splits)
      .group("transaction_splits.category_id")
      .sum("transaction_splits.amount")
      .except(transfer_category_id)
  end

  def remaining_split_balance_for(scope)
    scope
      .joins(:transaction_splits)
      .group(:id, :amount)
      .sum("transaction_splits.amount")
      .sum { |(_id, amount), split_total| amount - split_total }
  end

  def lookback_date_range
    lookback_end = date_range.start_date.to_date - 1.day
    lookback_start = lookback_end - 1.year + 1.day
    DateRange.new(lookback_start.beginning_of_day, lookback_end.end_of_day)
  end

  def first_booked_on
    Transaction.unscoped.minimum(:booked_at)&.to_date
  end

  def last_booked_on
    Transaction.unscoped.maximum(:booked_at)&.to_date
  end

  def months_between(first_month, last_month)
    (last_month.year * 12 + last_month.month) - (first_month.year * 12 + first_month.month)
  end
end
