class RebalancingService
  class InsufficientDataError < StandardError; end

  INCLUSION_RATE = 0.5  # Canadian capital gains inclusion rate

  def initialize(portfolio)
    @portfolio = portfolio
  end

  def generate_suggestion
    validate_portfolio!
    refresh_prices!

    current = compute_current_allocation
    target  = @portfolio.target_allocation.transform_values(&:to_f)
    drift   = compute_max_drift(current, target)
    trades  = compute_suggested_trades(current, target)
    tax     = estimate_tax_implications(trades)
    rationale = fetch_ai_rationale(current, target, trades, tax)

    @portfolio.rebalancing_suggestions.create!(
      current_allocation: current,
      target_allocation:  target,
      drift:              drift,
      suggested_trades:   trades,
      tax_implications:   tax,
      ai_rationale:       rationale,
      status:             "pending"
    )
  end

  private

  def validate_portfolio!
    raise InsufficientDataError, "Portfolio has no holdings" if @portfolio.holdings.empty?

    unless @portfolio.target_allocation.present? && @portfolio.target_allocation.values.any?
      raise InsufficientDataError, "Portfolio has no target allocation"
    end
  end

  def refresh_prices!
    symbols = @portfolio.holdings.pluck(:symbol).uniq
    symbols.each do |symbol|
      price = PriceHistory.current_price_for(symbol)
      next unless price

      @portfolio.holdings.by_symbol(symbol).update_all(current_price: price)
    end
    @portfolio.reload.refresh_total_value!
  end

  def compute_current_allocation
    total = @portfolio.holdings.sum(&:market_value)
    return {} if total.zero?

    @portfolio.holdings.each_with_object({}) do |holding, hash|
      hash[holding.symbol] = {
        "pct"          => ((holding.market_value / total) * 100).round(4),
        "value"        => holding.market_value.round(2),
        "asset_class"  => holding.asset_class,
        "account_type" => holding.account_type
      }
    end
  end

  # Max drift across all positions (largest deviation from target)
  def compute_max_drift(current, target)
    all_symbols = (current.keys + target.keys).uniq
    all_symbols.map do |sym|
      current_pct = current.dig(sym, "pct").to_f
      target_pct  = target[sym].to_f
      (current_pct - target_pct).abs
    end.max.to_f.round(4)
  end

  def compute_suggested_trades(current, target)
    total_value = @portfolio.total_value
    trades = []

    target.each do |symbol, target_pct|
      current_pct   = current.dig(symbol, "pct").to_f
      drift         = current_pct - target_pct
      next if drift.abs < 0.5  # ignore sub-0.5% drift (transaction cost threshold)

      holding = @portfolio.holdings.by_symbol(symbol).first
      next unless holding

      value_delta   = (drift / 100.0) * total_value
      qty_delta     = (value_delta / holding.current_price).round(4)
      action        = drift.positive? ? "sell" : "buy"

      trades << {
        "symbol"         => symbol,
        "action"         => action,
        "quantity"       => qty_delta.abs,
        "estimated_cost" => value_delta.abs.round(2),
        "current_pct"    => current_pct,
        "target_pct"     => target_pct,
        "drift"          => drift.round(4),
        "account_type"   => holding.account_type
      }
    end

    trades.sort_by { |t| -t["estimated_cost"].abs }
  end

  def estimate_tax_implications(trades)
    sell_trades = trades.select { |t| t["action"] == "sell" }
    return { "estimated_capital_gains" => 0.0, "notes" => "No sells required" } if sell_trades.empty?

    total_gains = sell_trades.sum do |trade|
      holding = @portfolio.holdings.by_symbol(trade["symbol"]).first
      next 0.0 unless holding

      proceeds        = trade["estimated_cost"]
      acb_total       = holding.acb_per_unit * trade["quantity"]
      gain            = proceeds - acb_total
      # Only non-registered accounts trigger taxable gains
      holding.account_type == "non_registered" ? gain : 0.0
    end

    {
      "estimated_capital_gains" => total_gains.round(2),
      "taxable_amount"          => (total_gains * INCLUSION_RATE).round(2),
      "tax_year"                => Date.current.year,
      "notes"                   => total_gains < 0 ? "Net capital loss — may be carried back 3 years" : nil
    }
  end

  def fetch_ai_rationale(current, target, trades, tax)
    client = Anthropic::Client.new(api_key: ENV.fetch("ANTHROPIC_API_KEY"))

    prompt = <<~PROMPT
      You are a Canadian investment advisor. Analyze this portfolio rebalancing and provide a concise,
      plain-English explanation (2-3 paragraphs) of:
      1. Why these specific trades are recommended
      2. The tax impact and which accounts to trade first (registered before non-registered)
      3. Any risk considerations

      Current allocation: #{current.to_json}
      Target allocation: #{target.to_json}
      Suggested trades: #{trades.to_json}
      Tax implications: #{tax.to_json}
    PROMPT

    response = client.messages(
      model:      "claude-opus-4-7",
      max_tokens: 500,
      messages:   [{ role: "user", content: prompt }]
    )

    response.dig("content", 0, "text")
  rescue => e
    Rails.logger.error("Anthropic API error in RebalancingService: #{e.message}")
    "AI rationale unavailable — please review the suggested trades manually."
  end
end
