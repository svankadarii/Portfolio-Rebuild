class PortfolioAnalyzer
  def initialize(portfolio)
    @portfolio = portfolio
    # Load all holdings once to avoid N+1 queries across multiple analysis methods
    @holdings    = portfolio.holdings.to_a
    @total_value = @holdings.sum(&:market_value)
  end

  # Returns percentage of total value for each asset class.
  # All asset classes present in the target allocation are always included (at 0.0 if not held),
  # so callers never need to guard against missing keys when comparing to target.
  def calculate_current_allocation
    result = target_allocation.transform_values { 0.0 }
    return result if @total_value.zero?

    holdings_by_asset_class.each do |asset_class, group|
      result[asset_class] = percent_of_total(group.sum(&:market_value))
    end

    result
  end

  # Returns signed percentage-point deviation from target (positive = over-allocated).
  # Covers asset classes that appear in either current holdings or target.
  def calculate_drift
    current = calculate_current_allocation

    all_classes = (current.keys + target_allocation.keys).uniq
    all_classes.each_with_object({}) do |asset_class, hash|
      hash[asset_class] = (current[asset_class].to_f - target_allocation[asset_class].to_f).round(2)
    end
  end

  # True when any asset class has drifted beyond the portfolio's configured threshold.
  def rebalancing_needed?
    threshold = @portfolio.rebalance_threshold.to_f
    calculate_drift.values.any? { |drift| drift.abs > threshold }
  end

  # Sorted descending by value; nil asset_class is grouped as "unclassified".
  def breakdown_by_asset_class
    return [] if @total_value.zero?

    holdings_by_asset_class.map do |asset_class, group|
      value = group.sum(&:market_value)
      {
        asset_class:           asset_class,
        holdings_count:        group.size,
        total_value:           value.round(2),
        allocation_percentage: percent_of_total(value)
      }
    end.sort_by { |row| -row[:total_value] }
  end

  # Sorted descending by value; nil account_type is grouped as "unclassified".
  def breakdown_by_account_type
    return [] if @total_value.zero?

    @holdings
      .group_by { |h| h.account_type || "unclassified" }
      .map do |account_type, group|
        value = group.sum(&:market_value)
        {
          account_type:          account_type,
          total_value:           value.round(2),
          allocation_percentage: percent_of_total(value)
        }
      end.sort_by { |row| -row[:total_value] }
  end

  def analyze
    {
      current_allocation:             calculate_current_allocation,
      target_allocation:              target_allocation,
      drift:                          calculate_drift,
      total_value:                    @total_value.round(2),
      rebalancing_threshold_breached: rebalancing_needed?,
      asset_allocation_breakdown:     breakdown_by_asset_class,
      account_type_breakdown:         breakdown_by_account_type
    }
  end

  private

  def target_allocation
    # Coerce stored JSONB values to Float; the jsonb column may return integers or strings
    @target_allocation ||= @portfolio.target_allocation.transform_values(&:to_f)
  end

  def holdings_by_asset_class
    @holdings_by_asset_class ||= @holdings.group_by { |h| h.asset_class || "unclassified" }
  end

  def percent_of_total(value)
    return 0.0 if @total_value.zero?
    ((value / @total_value) * 100).round(2)
  end
end
