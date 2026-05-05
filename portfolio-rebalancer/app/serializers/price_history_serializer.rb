class PriceHistorySerializer
  include JSONAPI::Serializer

  attributes :symbol, :price, :price_date, :currency, :source, :created_at
end
