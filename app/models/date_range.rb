# Represents a date range for filtering transactions
#
# Provides convenient factory methods to create common date ranges like last month,
# year-to-date, etc. Used primarily by Dashboard for temporal analysis.
class DateRange
  FILTERS = %w[last_month three_months year_to_date last_year current_month month_to_date].freeze

  # @return [Time] The start date of the range (inclusive)
  attr_reader :start_date #: untyped

  # @return [Time] The end date of the range (inclusive)
  attr_reader :end_date #: untyped

  # Creates a DateRange from custom start and end dates
  #
  # @param start_date [String, Date] The start date (inclusive)
  # @param end_date [String, Date] The end date (inclusive)
  # @return [DateRange, nil] A new DateRange instance with the specified dates
  #: (String | Date start_date, String | Date end_date) -> DateRange?
  def self.from_dates(start_date, end_date)
    parsed_start_date = Date.parse(start_date.to_s)
    parsed_end_date = Date.parse(end_date.to_s)

    return MonthRange.spanning(parsed_start_date, parsed_end_date) if whole_months?(parsed_start_date, parsed_end_date)

    new(parsed_start_date.beginning_of_day, parsed_end_date.end_of_day)
  rescue Date::Error
    nil
  end

  # A span that starts on the first day of a month and ends on the last day of a month
  #
  # @return [Boolean]
  #: (Date start_date, Date end_date) -> bool
  def self.whole_months?(start_date, end_date)
    start_date == start_date.beginning_of_month && end_date == end_date.end_of_month
  end
  private_class_method :whole_months?

  # Creates a DateRange from a predefined filter
  #
  # @param filter [String, nil] The filter name (last_month, three_months, year_to_date, last_year, current_month)
  #                             Defaults to current_month if not recognized
  # @return [DateRange] A new DateRange instance with appropriate start and end dates
  #: (String? filter) -> DateRange
  def self.from_filter(filter)
    case filter
    when "last_month"
      MonthRange.spanning(Time.current.last_month, Time.current.last_month)
    when "three_months"
      MonthRange.spanning(Time.current.months_ago(3), Time.current.last_month)
    when "year_to_date"
      new(Time.current.beginning_of_year,
          Time.current)
    when "last_year"
      MonthRange.spanning(Time.current.last_year.beginning_of_year, Time.current.last_year.end_of_year)
    when "month_to_date"
      new(Time.current.beginning_of_month,
          Time.current)
    else
      MonthRange.spanning(Time.current, Time.current)
    end
  end

  # Initializes a new DateRange
  #
  # @param start_date [Time] The start date (inclusive)
  # @param end_date [Time] The end date (inclusive)
  #: (untyped start_date, untyped end_date) -> void
  def initialize(start_date, end_date)
    @start_date = start_date
    @end_date = end_date
  end

  # Number of calendar days in the span, both ends included
  #
  # @return [Integer]
  #: () -> Integer
  def days
    (end_date.to_date - start_date.to_date).to_i + 1
  end

  # How many months a monthly budget counts for over this span: days / 30
  #
  # @return [Rational]
  #: () -> Rational
  def month_count
    Rational(days, 30)
  end

  # Returns the range as a Ruby Range object suitable for database queries
  #
  # @return [Range<Time>] The date range
  #: () -> Range[untyped]
  def to_range
    start_date..end_date
  end
end
