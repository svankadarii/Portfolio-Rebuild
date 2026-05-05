class TaxSummaryService
  def initialize(portfolio, tax_year = nil)
    @portfolio = portfolio
    @tax_year  = tax_year&.to_i || Date.current.year
  end

  def call
    events = @portfolio.tax_events.for_year(@tax_year).to_a

    total_gains  = events.select { |e| e.capital_gain.to_f > 0 }.sum { |e| e.capital_gain.to_f }
    total_losses = events.select { |e| e.capital_gain.to_f < 0 }.sum { |e| e.capital_gain.to_f }
    net_gain     = total_gains + total_losses
    taxable      = net_gain * 0.5  # 50% inclusion rate

    {
      tax_year:                @tax_year,
      total_capital_gains:     total_gains.round(2),
      total_capital_losses:    total_losses.round(2),
      net_capital_gain:        net_gain.round(2),
      taxable_capital_gain:    taxable.round(2),
      superficial_losses:      events.count(&:superficial_loss),
      disposition_count:       events.count { |e| e.event_type == "disposition" },
      dividend_income:         events.select { |e| e.event_type == "dividend" }
                                     .sum { |e| e.proceeds.to_f }.round(2)
    }
  end
end
