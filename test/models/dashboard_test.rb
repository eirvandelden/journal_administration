require "test_helper"

class DashboardTest < ActiveSupport::TestCase
  test "initializes with default filter" do
    dashboard = Dashboard.new

    assert_instance_of MonthRange, dashboard.date_range
  end

  test "period_start and period_end are the first and last day of the date range" do
    range = MonthRange.from_selection(filter: nil, from_month: "2026-02", to_month: "2026-04")
    dashboard = Dashboard.new(date_range: range)

    assert_equal Date.new(2026, 2, 1), dashboard.period_start
    assert_equal Date.new(2026, 4, 30), dashboard.period_end
  end

  test "initializes with explicit filter" do
    dashboard = Dashboard.new(filter: "last_year")

    assert_equal Time.current.last_year.beginning_of_year.to_date, dashboard.date_range.start_date.to_date
  end

  test "debit_transactions returns a hash" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_instance_of Hash, dashboard.debit_transactions
  end

  test "credit_transactions returns a hash" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_instance_of Hash, dashboard.credit_transactions
  end

  test "debit_total sums debit transaction values" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal dashboard.debit_transactions.values.sum, dashboard.debit_total
  end

  test "credit_sub_total sums credit transaction values" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal dashboard.credit_transactions.values.sum, dashboard.credit_sub_total
  end

  test "profit_or_loss equals debit_total minus credit_sub_total" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal dashboard.debit_total - dashboard.credit_sub_total, dashboard.profit_or_loss
  end

  test "credit_total equals credit_sub_total plus profit_or_loss" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal dashboard.credit_sub_total + dashboard.profit_or_loss, dashboard.credit_total
  end

  test "debit_transactions groups by parent category" do
    dashboard = Dashboard.new(filter: "year_to_date")

    keys = dashboard.debit_transactions.keys.compact

    assert keys.all? { |category| category.parent_category.nil? },
           "Expected all debit transaction keys to be parent (root) categories"
  end

  test "credit_transactions groups by parent category" do
    dashboard = Dashboard.new(filter: "year_to_date")

    keys = dashboard.credit_transactions.keys.compact

    assert keys.all? { |category| category.parent_category.nil? },
           "Expected all credit transaction keys to be parent (root) categories"
  end

  test "debit_transactions aggregates multiple child category amounts into parent" do
    dashboard = Dashboard.new(filter: "year_to_date")

    expected_total = 5250

    assert_equal expected_total, dashboard.debit_transactions[categories(:groceries)]
  end

  test "credit_transactions aggregates child category amounts into parent" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal transactions(:credit_salary).amount, dashboard.credit_transactions[categories(:income)]
  end

  test "excludes transfer transactions" do
    dashboard = Dashboard.new(filter: "year_to_date")

    transfer_category = categories(:transfer)

    assert_nil dashboard.debit_transactions[transfer_category]
    assert_nil dashboard.credit_transactions[transfer_category]
  end

  test "includes uncategorized transactions" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert dashboard.debit_transactions.key?(nil),
           "Expected uncategorized debit transactions to appear with nil key"
  end

  test "debit_transactions use split amounts for split transactions" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal 5250, dashboard.debit_transactions[categories(:groceries)]
  end

  test "debit_transactions keep remaining split balance uncategorized" do
    dashboard = Dashboard.new(filter: "year_to_date")

    assert_equal 3500, dashboard.debit_transactions[nil]
  end

  test "month_to_date filter uses beginning of month to now" do
    dashboard = Dashboard.new(filter: "month_to_date")

    assert_equal Time.current.beginning_of_month.to_date, dashboard.date_range.start_date.to_date
    assert_in_delta Time.current, dashboard.date_range.end_date, 5.seconds
  end

  test "initializes with custom start_date and end_date" do
    dashboard = Dashboard.new(start_date: "2026-03-01", end_date: "2026-03-31")

    assert_equal Date.parse("2026-03-01"), dashboard.date_range.start_date.to_date
    assert_equal Date.parse("2026-03-31"), dashboard.date_range.end_date.to_date
  end

  test "custom start_date and end_date override filter" do
    dashboard = Dashboard.new(filter: "last_year", start_date: "2026-03-01", end_date: "2026-03-31")

    assert_equal Date.parse("2026-03-01"), dashboard.date_range.start_date.to_date
    assert_equal Date.parse("2026-03-31"), dashboard.date_range.end_date.to_date
  end

  class ChartLabels < ActiveSupport::TestCase
    test "returns an array of strings in the same order as credit_transactions" do
      dashboard = Dashboard.new(filter: "year_to_date")
      labels = dashboard.chart_labels
      keys = dashboard.credit_transactions.keys

      assert_equal keys.size, labels.size
      assert labels.all? { |l| l.is_a?(String) }
    end

    test "maps nil category key to translated uncategorized label" do
      dashboard = Dashboard.new(filter: "year_to_date")

      nil_index = dashboard.credit_transactions.keys.index(nil)
      assert_equal I18n.t("common.uncategorized"), dashboard.chart_labels[nil_index] if nil_index
    end
  end

  class HistoricalAverages < ActiveSupport::TestCase
    test "returns array of same length as chart_labels" do
      dashboard = Dashboard.new(filter: "year_to_date")

      assert_equal dashboard.chart_labels.size, dashboard.historical_averages.size
    end

    test "historical averages are Integer cents" do
      booked_at = Time.zone.parse("2025-06-15 12:00")
      in_range = Time.zone.parse("2026-01-10 12:00")
      [ booked_at, in_range ].each do |time|
        Credit.create!(amount: 10_001, booked_at: time, interest_at: time,
                       debitor: accounts(:employer), creditor: accounts(:checking), category: categories(:income))
      end

      dashboard = Dashboard.new(start_date: "2026-01-01", end_date: "2026-01-31")
      average = dashboard.historical_averages[dashboard.credit_transactions.keys.index(categories(:income))]

      assert_instance_of Integer, average
      assert_equal (Rational(10_001, 365) * 31).round, average
    end

    test "returns zeros when no prior-year data exists" do
      # Fixtures are booked in current month; year_to_date lookback covers the previous year
      dashboard = Dashboard.new(filter: "year_to_date")

      assert dashboard.historical_averages.all? { |v| v.zero? },
             "Expected all historical averages to be zero when no prior-year transactions exist"
    end
  end

  class ActiveBudget < ActiveSupport::TestCase
    setup do
      BudgetCategory.delete_all
      Budget.delete_all
    end

    test "returns nil when no active budget exists" do
      dashboard = Dashboard.new(filter: "year_to_date")

      assert_nil dashboard.active_budget
    end

    test "returns nil when date range is outside all budgets" do
      Budget.create!(starts_at: 1.month.ago, ends_at: 1.week.ago)

      dashboard = Dashboard.new(start_date: "2024-01-01", end_date: "2024-01-31")

      assert_nil dashboard.active_budget
    end

    test "returns budget overlapping the selected date range" do
      past_budget = Budget.create!(starts_at: 3.months.ago, ends_at: 2.months.ago)

      dashboard = Dashboard.new(
        start_date: 3.months.ago.to_date.to_s,
        end_date: 2.months.ago.to_date.to_s
      )

      assert_equal past_budget, dashboard.active_budget
    end

    test "returns nil when the selected range extends outside the budget period" do
      Budget.create!(starts_at: Time.zone.parse("2026-03-01"))

      dashboard = Dashboard.new(start_date: "2026-01-01", end_date: "2026-12-31")

      assert_nil dashboard.active_budget
    end

    test "returns period-specific budget, not the currently active one, for a past range" do
      Budget.create!(starts_at: 1.month.ago, ends_at: 1.week.ago)
      past_budget = Budget.create!(starts_at: 3.months.ago, ends_at: 2.months.ago)

      dashboard = Dashboard.new(
        start_date: 3.months.ago.to_date.to_s,
        end_date: 2.months.ago.to_date.to_s
      )

      assert_equal past_budget, dashboard.active_budget
    end
  end

  class BudgetAmounts < ActiveSupport::TestCase
    setup do
      BudgetCategory.delete_all
      Budget.delete_all
    end

    test "returns empty hash when no active budget" do
      dashboard = Dashboard.new(filter: "year_to_date")

      assert_equal({}, dashboard.budget_amounts)
    end

    test "excludes transfer categories from budget amounts" do
      budget = Budget.create!(starts_at: Time.current.beginning_of_month)
      BudgetCategory.new(budget:, category: categories(:transfer), amount: 100).save(validate: false)

      dashboard = Dashboard.new(filter: "month_to_date")

      assert_not_includes dashboard.budget_amounts.keys, categories(:transfer)
    end

    test "scales the monthly budget to the number of months in the selected range" do
      budget = Budget.create!(starts_at: Time.zone.parse("2026-01-01"))
      BudgetCategory.create!(budget:, category: categories(:groceries), amount: 10_000)

      dashboard = Dashboard.new(start_date: "2026-01-01", end_date: "2026-03-31")

      assert_equal 30_000, dashboard.budget_amounts[categories(:groceries)]
    end

    test "budget amounts are Integer cents scaled to the period" do
      budget = Budget.create!(starts_at: Time.zone.parse("2026-01-01"))
      BudgetCategory.create!(budget:, category: categories(:groceries), amount: 1_001)

      dashboard = Dashboard.new(start_date: "2026-01-01", end_date: "2026-01-10")

      assert_equal 334, dashboard.budget_amounts[categories(:groceries)]
      assert_instance_of Integer, dashboard.budget_amounts[categories(:groceries)]
    end

    test "multiplies by the month count" do
      budget = Budget.create!(starts_at: Time.zone.parse("2025-01-01"))
      BudgetCategory.create!(budget:, category: categories(:groceries), amount: 1480)

      { %w[2026-10-01 2026-10-31] => 1, %w[2026-02-01 2026-02-28] => 1, %w[2026-01-01 2026-03-31] => 3 }
        .each do |(start_date, end_date), months|
          dashboard = Dashboard.new(start_date:, end_date:)

          assert_equal 1480 * months, dashboard.budget_amounts[categories(:groceries)]
        end
    end

    test "exact days that are not whole months keep the budget goal at days over thirty" do
      budget = Budget.create!(starts_at: Time.zone.parse("2025-01-01"))
      BudgetCategory.create!(budget:, category: categories(:groceries), amount: 300)

      dashboard = Dashboard.new(start_date: "2026-10-01", end_date: "2026-10-20")

      assert_in_delta 200, dashboard.budget_amounts[categories(:groceries)]
    end
  end

  class SelectableMonths < ActiveSupport::TestCase
    setup do
      Chattel.update_all(purchase_transaction_id: nil)
      Transaction.destroy_all
    end

    test "uses a given date_range" do
      range = MonthRange.from_selection(filter: nil, from_month: "2026-02", to_month: "2026-03")

      assert_same range, Dashboard.new(date_range: range).date_range
    end

    test "runs newest first from the first booked month through the current month" do
      travel_to Time.zone.local(2026, 10, 22) do
        book_debit_on Time.zone.local(2026, 8, 15)

        months = Dashboard.new(filter: "current_month").selectable_months

        assert_equal [ "2026-10", "2026-09", "2026-08" ], months.map { |month| month.strftime("%Y-%m") }
        assert(months.all? { |month| month.day == 1 })
      end
    end

    test "includes a future booked month" do
      travel_to Time.zone.local(2026, 10, 22) do
        book_debit_on Time.zone.local(2026, 12, 3)

        months = Dashboard.new(filter: "current_month").selectable_months

        assert_equal Date.new(2026, 12, 1), months.first
      end
    end

    test "includes a period before the first booking" do
      travel_to Time.zone.local(2026, 10, 22) do
        book_debit_on Time.zone.local(2026, 8, 15)
        range = MonthRange.from_selection(filter: nil, from_month: "2026-05", to_month: "2026-06")

        months = Dashboard.new(date_range: range).selectable_months

        assert_equal Date.new(2026, 5, 1), months.last
      end
    end

    test "is the period and the current month when nothing is booked" do
      travel_to Time.zone.local(2026, 10, 22) do
        range = MonthRange.from_selection(filter: nil, from_month: "2026-08", to_month: "2026-09")

        months = Dashboard.new(date_range: range).selectable_months

        assert_equal [ "2026-10", "2026-09", "2026-08" ], months.map { |month| month.strftime("%Y-%m") }
      end
    end

    test "runs two queries, however often it is called" do
      dashboard = Dashboard.new(filter: "current_month")

      assert_queries_count(2) do
        dashboard.selectable_months
        dashboard.selectable_months
      end
    end

    test "current_year in October counts a January debit and not a November one" do
      travel_to Time.zone.local(2026, 10, 22) do
        book_debit_on Time.zone.local(2026, 1, 15), amount: 10
        book_debit_on Time.zone.local(2026, 11, 15), amount: 99
        range = MonthRange.from_selection(filter: "current_year", from_month: nil, to_month: nil)

        assert_equal 10, Dashboard.new(date_range: range).debit_total
      end
    end

    private

    def book_debit_on(booked_at, amount: 10)
      Debit.create!(
        amount:, booked_at:, interest_at: booked_at, category: categories(:household),
        debitor: accounts(:checking), creditor: accounts(:albert_heijn)
      )
    end
  end

  class BudgetActuals < ActiveSupport::TestCase
    test "budget actuals are Integer cents" do
      booked_at = 10.days.from_now
      Debit.create!(
        amount: 8000, booked_at:, interest_at: booked_at,
        debitor: accounts(:checking), creditor: accounts(:albert_heijn), category: categories(:groceries)
      )
      Credit.create!(
        amount: 2000, booked_at:, interest_at: booked_at,
        debitor: accounts(:albert_heijn), creditor: accounts(:checking), category: categories(:groceries)
      )

      dashboard = Dashboard.new(start_date: 9.days.from_now.to_date.to_s, end_date: 11.days.from_now.to_date.to_s)

      assert_equal 6000, dashboard.budget_actuals[categories(:groceries)]
      assert_instance_of Integer, dashboard.budget_actuals[categories(:groceries)]
    end

    test "charging a payment leaves its category and what it counts in the monthly budget unchanged" do
      payment = transactions(:gift_payment)

      payment.update!(appropriation: appropriations(:birthday_etienne))

      dashboard = Dashboard.new(start_date: "2026-11-20", end_date: "2026-11-20")

      assert_equal categories(:gifts), payment.reload.category
      assert_equal 4000, dashboard.budget_actuals[categories(:gifts)]
    end
  end

  class BudgetSummaryTest < ActiveSupport::TestCase
    test "budget_summary adds up this month's planned and actual debit amounts" do
      summary = Dashboard.new.budget_summary
      dashboard = Dashboard.new
      debit_budgets = dashboard.budget_amounts.select { |category, _| category.debit? }
      debit_actuals = dashboard.budget_actuals.select { |category, _| category.debit? }

      assert_equal debit_budgets.values.sum, summary.planned
      assert_equal debit_actuals.values.sum, summary.spent
    end

    test "left is planned minus spent" do
      summary = Dashboard::BudgetSummary.new(planned: 20_000, spent: 7_500)

      assert_equal 12_500, summary.left
    end

    test "budget_summary is nil without an active budget" do
      BudgetCategory.delete_all
      Budget.delete_all

      assert_nil Dashboard.new.budget_summary
    end

    test "a refund counts against its spending" do
      before = Dashboard.new.budget_summary
      refund = Credit.create!(
        creditor: accounts(:checking), debitor: accounts(:albert_heijn), category: categories(:groceries),
        amount: 1_000, booked_at: Time.current, interest_at: Time.current
      )
      after = Dashboard.new.budget_summary

      assert_equal before.spent - refund.amount, after.spent
    end

    test "a split part counts in its own category" do
      before = Dashboard.new.budget_summary
      payment = Debit.create!(
        creditor: accounts(:albert_heijn), debitor: accounts(:checking), category: categories(:groceries),
        amount: 3_000, booked_at: Time.current, interest_at: Time.current
      )
      payment.transaction_splits.create!(category: categories(:household), amount: 3_000)
      after = Dashboard.new.budget_summary

      assert_equal before.spent + 3_000, after.spent
    end
  end
end
