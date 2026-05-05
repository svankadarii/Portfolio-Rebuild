class RebalancingSuggestionSerializer
  include JSONAPI::Serializer

  attributes :current_allocation, :target_allocation, :drift,
             :suggested_trades, :tax_implications, :ai_rationale,
             :status, :expires_at, :created_at

  attribute :expired do |suggestion|
    suggestion.expired?
  end

  attribute :total_trade_value do |suggestion|
    suggestion.total_trade_value.round(2)
  end

  belongs_to :portfolio
end
