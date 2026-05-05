class HoldingSerializer
  include JSONAPI::Serializer

  attributes :symbol, :security_name, :quantity, :purchase_price,
             :current_price, :acb, :asset_class, :account_type,
             :currency, :exchange, :metadata, :created_at

  attribute :market_value do |holding|
    holding.market_value.round(2)
  end

  attribute :unrealized_gain do |holding|
    holding.unrealized_gain&.round(2)
  end

  attribute :unrealized_gain_pct do |holding|
    next nil if holding.current_price.nil? || holding.acb_per_unit.zero?
    (((holding.current_price - holding.acb_per_unit) / holding.acb_per_unit) * 100).round(2)
  end

  belongs_to :portfolio
  has_many   :tax_events
end
