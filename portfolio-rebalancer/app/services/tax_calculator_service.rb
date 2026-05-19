class TaxCalculatorService
  # Canada Revenue Agency rules as of 2024 tax year
  INCLUSION_RATE        = 0.5   # only 50% of a capital gain is included in taxable income
  DEFAULT_MARGINAL_RATE = 0.43  # combined federal + provincial; override per user
  MAX_HARVEST_RESULTS   = 5

  # All registered account types — trades inside these accounts do not trigger
  # capital gains tax because the CRA defers (RRSP/LIRA/RESP) or exempts (TFSA/FHSA) taxation
  REGISTERED_ACCOUNTS = %w[TFSA RRSP FHSA RESP LIRA].freeze

  def initialize(portfolio, suggested_trades, marginal_rate: DEFAULT_MARGINAL_RATE)
    @portfolio        = portfolio
    @suggested_trades = Array(suggested_trades)
    @marginal_rate    = marginal_rate.to_f

    # Index by upcased symbol once so every subsequent lookup is O(1)
    @holdings_by_symbol = portfolio.holdings.to_a.index_by { |h| h.symbol.upcase }
  end

  # Sum of all positive capital gains from proposed sell trades in non-registered accounts.
  # Gains inside TFSA/RRSP/FHSA/RESP/LIRA are excluded — they are not taxable events.
  def calculate_total_gains
    taxable_gains_from_sells.select { |g| g > 0 }.sum.round(2)
  end

  # Sum of all capital losses from proposed sell trades (returned as a positive number).
  # Only non-registered losses are included; losses inside registered accounts have no tax value.
  def calculate_total_losses
    taxable_gains_from_sells.select { |g| g < 0 }.sum.abs.round(2)
  end

  # Net gain after losses offset gains.  Losses are capped at the gain amount —
  # excess losses cannot reduce other income in the current year (they carry forward).
  def net_capital_gains
    (calculate_total_gains - calculate_total_losses).round(2)
  end

  # The portion of net gains that must be added to taxable income (50% inclusion rate).
  def taxable_amount
    return 0.0 if net_capital_gains <= 0
    (net_capital_gains * INCLUSION_RATE).round(2)
  end

  # Dollar amount of tax owed on these trades at the user's marginal rate.
  def estimated_tax
    (taxable_amount * @marginal_rate).round(2)
  end

  # Holdings currently sitting at an unrealized loss in non-registered accounts.
  # Selling these offsets gains elsewhere — a strategy called tax-loss harvesting.
  # Only non-registered holdings qualify; losses inside TFSA/RRSP have no tax value.
  def tax_loss_harvesting_opportunities
    @holdings_by_symbol.values
      .select { |h| non_registered_holding?(h) && h.unrealized_gain.to_f < 0 }
      .sort_by { |h| h.unrealized_gain.to_f }   # most negative (largest loss) first
      .first(MAX_HARVEST_RESULTS)
      .map do |h|
        {
          symbol:   h.symbol,
          loss:     h.unrealized_gain.to_f.abs.round(2),
          quantity: h.quantity.to_f
        }
      end
  end

  # Recommends the order to execute trades to minimise the current-year tax bill.
  # If harvestable losses cover the gains, prioritise selling losers first.
  # Otherwise, execute inside registered accounts before touching non-registered.
  def execution_strategy
    harvestable   = tax_loss_harvesting_opportunities.sum { |o| o[:loss] }
    taxable_gains = [net_capital_gains, 0.0].max

    if harvestable > 0 && harvestable >= taxable_gains
      symbols = tax_loss_harvesting_opportunities.map { |o| o[:symbol] }.join(", ")
      "Execute harvesting sells first (#{symbols}) in non-registered accounts to realise " \
        "$#{harvestable.round(2)} in losses, fully offsetting projected gains. " \
        "Then complete remaining trades inside TFSA, RRSP, and other registered accounts. " \
        "Do not repurchase any harvested security within 30 days — the CRA superficial loss rule will deny the loss."
    else
      "Execute trades in registered accounts first to shelter gains from tax: " \
        "TFSA (gains permanently tax-free), then RRSP/FHSA (tax-deferred), then RESP/LIRA. " \
        "Complete non-registered trades last. " \
        "#{"Consider harvesting $#{harvestable.round(2)} in available losses before year-end. " if harvestable > 0}" \
        "Estimated tax on non-registered trades: $#{estimated_tax}."
    end
  end

  # Per-account breakdown showing that registered accounts incur zero tax
  # and non-registered accounts bear the full capital gains liability.
  def tax_by_account_type
    gains_by_account = compute_gains_by_account

    # Include all account types present in the portfolio, even those with no sell trades
    all_types = @holdings_by_symbol.values
                                   .map { |h| h.account_type || "non_registered" }
                                   .uniq

    all_types.map do |account_type|
      gain         = gains_by_account[account_type].to_f
      is_taxable   = non_registered_account_type?(account_type) && gain > 0
      tax_on_gains = is_taxable ? (gain * INCLUSION_RATE * @marginal_rate).round(2) : 0.0

      {
        account_type:  account_type,
        capital_gain:  gain.round(2),
        estimated_tax: tax_on_gains
      }
    end.sort_by { |row| -row[:estimated_tax] }
  end

  def calculate_tax_impact
    {
      total_capital_gains:               calculate_total_gains,
      total_capital_losses:              calculate_total_losses,
      net_capital_gains:                 net_capital_gains,
      taxable_amount:                    taxable_amount,
      estimated_tax_liability:           estimated_tax,
      effective_inclusion_rate:          INCLUSION_RATE,
      marginal_tax_rate:                 @marginal_rate,
      tax_loss_harvesting_opportunities: tax_loss_harvesting_opportunities,
      account_execution_strategy:        execution_strategy,
      tax_impact_by_account:             tax_by_account_type,
      superficial_loss_warning:          superficial_loss_warning
    }
  end

  private

  def sell_trades
    @sell_trades ||= @suggested_trades.select { |t| t["action"] == "sell" }
  end

  # Gain amounts for every non-registered sell trade (can be negative = loss).
  # This array intentionally excludes registered-account trades so totals reflect
  # only the amounts that are actually taxable.
  def taxable_gains_from_sells
    @taxable_gains_from_sells ||= sell_trades.filter_map do |trade|
      holding = holding_for(trade)
      next unless holding
      next if registered_holding?(holding)

      gain_for(trade, holding)
    end
  end

  # Gain/loss for a single trade using ACB (Adjusted Cost Base) as the cost.
  # ACB is the correct Canadian cost basis — it averages across all purchase lots
  # and is tracked on the holding via Holding#acb_per_unit.
  def gain_for(trade, holding)
    trade["quantity"].to_f * (holding.current_price.to_f - holding.acb_per_unit.to_f)
  end

  def holding_for(trade)
    @holdings_by_symbol[trade["symbol"]&.upcase]
  end

  def registered_holding?(holding)
    REGISTERED_ACCOUNTS.include?(holding.account_type)
  end

  def non_registered_holding?(holding)
    !registered_holding?(holding)
  end

  def non_registered_account_type?(account_type)
    !REGISTERED_ACCOUNTS.include?(account_type)
  end

  # Computes raw capital gain (pre-tax) per account type across all sell trades,
  # including registered accounts so the breakdown table is complete.
  def compute_gains_by_account
    sell_trades.each_with_object(Hash.new(0.0)) do |trade, acc|
      holding = holding_for(trade)
      next unless holding

      account = holding.account_type || "non_registered"
      acc[account] += gain_for(trade, holding)
    end
  end

  # Advisory warning about the CRA superficial loss rule (ITA s.54).
  # A loss is denied if the same or identical security is repurchased within
  # 30 days before or after the sale.  We can flag the risk but cannot enforce it
  # since we don't know the investor's future repurchase intentions.
  def superficial_loss_warning
    opportunities = tax_loss_harvesting_opportunities
    return nil if opportunities.empty?

    symbols = opportunities.map { |o| o[:symbol] }.join(", ")
    "Superficial loss rule (ITA s.54): if you harvest losses on #{symbols}, " \
      "do not repurchase the same or an identical security within 30 calendar days " \
      "before or after the sale date. The CRA will add the denied loss back to the ACB " \
      "of the repurchased security, deferring rather than eliminating the loss."
  end
end
