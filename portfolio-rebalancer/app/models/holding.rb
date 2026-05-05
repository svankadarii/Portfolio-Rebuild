class Holding < ApplicationRecord
  belongs_to :portfolio
  has_many :tax_events, dependent: :destroy

  ASSET_CLASSES = %w[equities fixed_income cash real_estate commodities crypto].freeze
  ACCOUNT_TYPES = %w[TFSA RRSP FHSA non_registered RESP LIRA].freeze

  validates :symbol,         presence: true, length: { maximum: 20 }
  validates :quantity,       numericality: { greater_than: 0 }
  validates :purchase_price, numericality: { greater_than_or_equal_to: 0 }
  validates :current_price,  numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :acb,            numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :asset_class,    inclusion: { in: ASSET_CLASSES }, allow_nil: true
  validates :account_type,   inclusion: { in: ACCOUNT_TYPES }, allow_nil: true
  validates :symbol,         uniqueness: { scope: :portfolio_id,
                                           message: "already exists in this portfolio" }

  before_save { self.symbol = symbol.upcase.strip }
  before_create :set_initial_acb

  scope :by_symbol,       ->(sym)  { where(symbol: sym.upcase) }
  scope :by_asset_class,  ->(klass) { where(asset_class: klass) }
  scope :by_account_type, ->(type)  { where(account_type: type) }
  scope :registered,      ->        { where(account_type: %w[TFSA RRSP FHSA RESP LIRA]) }
  scope :non_registered,  ->        { where(account_type: "non_registered") }

  def market_value
    quantity * (current_price || purchase_price)
  end

  def unrealized_gain
    return nil if current_price.nil?
    (current_price - acb_per_unit) * quantity
  end

  def acb_per_unit
    acb || purchase_price
  end

  # Update ACB using the standard Canadian averaged-cost method when shares are added
  def update_acb_for_purchase!(new_quantity, new_price_per_unit)
    old_total_acb = (acb || purchase_price) * quantity
    new_total_acb = new_price_per_unit * new_quantity
    total_quantity = quantity + new_quantity
    new_acb = (old_total_acb + new_total_acb) / total_quantity

    update!(acb: new_acb.round(6), quantity: total_quantity)
  end

  private

  def set_initial_acb
    self.acb ||= purchase_price
  end
end
