class TaxEvent < ApplicationRecord
  belongs_to :holding

  EVENT_TYPES = %w[disposition dividend return_of_capital superficial_loss stock_split].freeze

  validates :event_type,  presence: true, inclusion: { in: EVENT_TYPES }
  validates :quantity,    numericality: { greater_than: 0 }
  validates :price,       numericality: { greater_than_or_equal_to: 0 }
  validates :tax_year,    presence: true,
                          numericality: { only_integer: true, greater_than: 1900 }
  validates :event_date,  presence: true

  before_validation :compute_proceeds_and_gain

  scope :for_year,      ->(year)  { where(tax_year: year) }
  scope :dispositions,  ->        { where(event_type: "disposition") }
  scope :gains,         ->        { where("capital_gain > 0") }
  scope :losses,        ->        { where("capital_gain < 0") }

  def net_capital_gain
    return 0.0 if superficial_loss?
    capital_gain.to_f
  end

  def taxable_gain
    # Canada: 50% inclusion rate (2024 budget proposed 2/3 above $250k — simplified here)
    net_capital_gain * 0.5
  end

  private

  def compute_proceeds_and_gain
    return unless quantity.present? && price.present?

    self.proceeds     = (quantity * price).round(2)
    self.tax_year   ||= event_date&.year

    if acb_at_event.present?
      self.capital_gain = (proceeds - (quantity * acb_at_event)).round(2)
    end
  end
end
