class TaxEventSerializer
  include JSONAPI::Serializer

  attributes :event_type, :quantity, :price, :proceeds,
             :acb_at_event, :capital_gain, :tax_year,
             :event_date, :superficial_loss, :metadata, :created_at

  attribute :net_capital_gain do |event|
    event.net_capital_gain.round(2)
  end

  attribute :taxable_gain do |event|
    event.taxable_gain.round(2)
  end

  belongs_to :holding
end
