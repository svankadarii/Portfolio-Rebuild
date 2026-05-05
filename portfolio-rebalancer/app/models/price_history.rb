class PriceHistory < ApplicationRecord
  SOURCES = %w[yahoo_finance tsx manual alpha_vantage].freeze

  validates :symbol,     presence: true
  validates :price,      numericality: { greater_than: 0 }
  validates :price_date, presence: true
  validates :symbol,     uniqueness: { scope: :price_date,
                                       message: "already has a price for this date" }
  validates :source,     inclusion: { in: SOURCES }, allow_nil: true

  before_save { self.symbol = symbol.upcase.strip }

  scope :for_symbol,      ->(sym)         { where(symbol: sym.upcase) }
  scope :since,           ->(date)        { where("price_date >= ?", date) }
  scope :between,         ->(from, to)    { where(price_date: from..to) }
  scope :latest_per_symbol, -> {
    # One CTE to get max date per symbol, then join back for the price
    from(
      PriceHistory
        .select("DISTINCT ON (symbol) *")
        .order("symbol, price_date DESC"),
      :price_histories
    )
  }

  def self.current_price_for(symbol)
    for_symbol(symbol).order(price_date: :desc).pick(:price)
  end

  def self.bulk_upsert(records)
    # records: [{ symbol:, price:, price_date:, source: }, ...]
    upsert_all(
      records.map { |r| r.merge(created_at: Time.current, updated_at: Time.current) },
      unique_by: [:symbol, :price_date]
    )
  end
end
