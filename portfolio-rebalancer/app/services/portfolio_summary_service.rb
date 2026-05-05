class PortfolioSummaryService
  def initialize(portfolio)
    @portfolio = portfolio
  end

  def call
    {
      portfolio_id:        @portfolio.id,
      name:                @portfolio.name,
      total_value:         @portfolio.total_value,
      currency:            @portfolio.currency,
      current_allocation:  build_current_allocation,
      asset_class_breakdown: build_asset_class_breakdown,
      account_type_breakdown: build_account_type_breakdown,
      performance:         build_performance_summary,
      drift_from_target:   compute_drifts,
      needs_rebalancing:   needs_rebalancing?,
      last_rebalanced_at:  @portfolio.last_rebalanced_at
    }
  end

  private

  def holdings
    @holdings ||= @portfolio.holdings.to_a
  end

  def total_market_value
    @total_market_value ||= holdings.sum(&:market_value)
  end

  def build_current_allocation
    return {} if total_market_value.zero?

    holdings.each_with_object({}) do |h, hash|
      hash[h.symbol] = {
        pct:          ((h.market_value / total_market_value) * 100).round(2),
        value:        h.market_value.round(2),
        asset_class:  h.asset_class,
        account_type: h.account_type
      }
    end
  end

  def build_asset_class_breakdown
    return {} if total_market_value.zero?

    holdings.group_by(&:asset_class).transform_values do |group|
      value = group.sum(&:market_value)
      { pct: ((value / total_market_value) * 100).round(2), value: value.round(2) }
    end
  end

  def build_account_type_breakdown
    return {} if total_market_value.zero?

    holdings.group_by(&:account_type).transform_values do |group|
      value = group.sum(&:market_value)
      { pct: ((value / total_market_value) * 100).round(2), value: value.round(2) }
    end
  end

  def build_performance_summary
    total_cost  = holdings.sum { |h| h.quantity * h.acb_per_unit }
    total_gain  = total_market_value - total_cost

    {
      total_cost:            total_cost.round(2),
      total_market_value:    total_market_value.round(2),
      total_unrealized_gain: total_gain.round(2),
      total_gain_pct:        total_cost.zero? ? 0.0 : ((total_gain / total_cost) * 100).round(2)
    }
  end

  def compute_drifts
    target = @portfolio.target_allocation
    return {} if target.blank?

    current_pcts = build_current_allocation.transform_values { |v| v[:pct] }
    all_symbols  = (current_pcts.keys + target.keys).uniq

    all_symbols.each_with_object({}) do |sym, hash|
      hash[sym] = {
        current: current_pcts[sym].to_f,
        target:  target[sym].to_f,
        drift:   (current_pcts[sym].to_f - target[sym].to_f).round(2)
      }
    end
  end

  def needs_rebalancing?
    drifts = compute_drifts.values.map { |v| v[:drift].abs }
    drifts.any? { |d| d >= @portfolio.rebalance_threshold }
  end
end
