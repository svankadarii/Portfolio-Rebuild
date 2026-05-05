class PortfolioSerializer
  include JSONAPI::Serializer

  attributes :name, :target_allocation, :total_value, :currency,
             :status, :rebalance_threshold, :last_rebalanced_at, :created_at

  attribute :holdings_count do |portfolio|
    portfolio.holdings.size
  end

  attribute :current_allocation do |portfolio|
    total = portfolio.holdings.sum(&:market_value)
    next {} if total.zero?

    portfolio.holdings.each_with_object({}) do |h, hash|
      hash[h.symbol] = {
        pct:   ((h.market_value / total) * 100).round(2),
        value: h.market_value.round(2)
      }
    end
  end

  belongs_to :user
  has_many   :holdings
end
